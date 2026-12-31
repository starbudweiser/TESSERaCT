import Foundation
import Testing
@testable import DiskTools

@Suite struct BeFileSystemTests {
    private let url = FileManager.default.temporaryDirectory.appending(path: "tctl-tests-\(UUID().uuidString)")

    /// A volume of 1024-byte blocks holding `home/config/settings/kernel/drivers/sample/vesa`: for each
    /// directory an inode and the block of its tree, then the file's inode, in block 16.
    private func volume(cleanJournal: Bool = true) throws -> Data {
        var data = Data(count: 24 * 1024)
        func put(_ value: Int, _ offset: Int, _ count: Int) {
            for byte in 0..<count { data[offset + byte] = UInt8(truncatingIfNeeded: value >> (8 * byte)) }
        }
        func put(_ text: String, _ offset: Int) { data.replaceSubrange(offset..<offset + text.utf8.count, with: text.utf8) }
        func run(_ block: Int, _ offset: Int) { put(block, offset + 4, 2); put(1, offset + 6, 2) }
        put("1SFBEGIB", 544)
        put(1024, 552, 4)
        put(24, 560, 8)
        put(17, 568, 8)
        put(1024, 576, 4)
        put(1, 584, 4)
        put(13, 588, 4)
        put(1, 592, 4)
        put(0x434C_454E, 596, 4)
        put(cleanJournal ? 0 : 1, 616, 8)
        run(2, 628)
        for block in 0..<17 { data[1024 + block / 8] |= 1 << (block % 8) }
        let names = ["home", "config", "settings", "kernel", "drivers", "sample", "vesa"]
        for (index, name) in names.enumerated() {
            let inode = (2 + 2 * index) * 1024, tree = (3 + 2 * index) * 1024
            put(0x3BBE_0AD9, inode, 4)
            run(3 + 2 * index, inode + 72)
            put(0x69F6_C2E8, tree, 4)
            put(512, tree + 4, 4)
            put(512, tree + 16, 8)
            let node = tree + 512
            put(-1, node + 16, 8)
            put(1, node + 24, 2)
            put(name.utf8.count, node + 26, 2)
            put(name, node + 28)
            let lengths = node + (28 + name.utf8.count + 7) / 8 * 8
            put(name.utf8.count, lengths, 2)
            put(4 + 2 * index, lengths + 2, 8)
        }
        put(0x3BBE_0AD9, 16 * 1024, 4)
        return data
    }

    @Test func givesBeOSItsScreenModeAndOnlyOnce() throws {
        defer { try? FileManager.default.removeItem(at: url) }
        try volume().write(to: url)
        BeOSMedia.setDisplayMode(onVolume: url)
        let data = try Data(contentsOf: url)
        // The names of `drivers`, in order: "sample", then the new one.
        let node = 13 * 1024 + 512
        #expect(data[node + 24] == 2)
        #expect(String(decoding: data[node + 28..<node + 38], as: UTF8.self) == "samplevesa")
        // Its inode took the first free block, its contents the next.
        #expect(data[node + 40 + 4 + 8] == 17)
        #expect(data[17 * 1024 + 72 + 4] == 18)
        #expect(String(decoding: data[18 * 1024..<18 * 1024 + BeOSMedia.displayMode.utf8.count], as: UTF8.self) == BeOSMedia.displayMode)
        #expect(data[1024 + 2] == 0b0000_0111)
        #expect(data[568] == 19)
        BeOSMedia.setDisplayMode(onVolume: url)
        #expect(try Data(contentsOf: url) == data)
    }

    @Test func leavesAVolumeWithSomethingInItsJournalAlone() throws {
        defer { try? FileManager.default.removeItem(at: url) }
        let before = try volume(cleanJournal: false)
        try before.write(to: url)
        BeOSMedia.setDisplayMode(onVolume: url)
        #expect(try Data(contentsOf: url) == before)
    }
}
