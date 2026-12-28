import Foundation
import Testing
@testable import DiskTools

@Suite struct BeOSMediaTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: "tctl-tests-\(UUID().uuidString)")

    /// A CD of an ISO 9660 track of 20 sectors and, from sector 23 on, an Intel Be File System of 3.
    private func disc(raw: Bool, bigEndian: Bool = false) throws -> URL {
        var sectors = [[UInt8]](repeating: [UInt8](repeating: 0, count: 2048), count: 30)
        sectors[16].replaceSubrange(1..<6, with: Array("CD001".utf8))
        sectors[16][80] = 20
        sectors[23].replaceSubrange(512..<516, with: Array("Test".utf8))
        sectors[23].replaceSubrange(544..<552, with: Array((bigEndian ? "BFS1BIGE" : "1SFBEGIB").utf8))
        sectors[23][553] = 8 // 2048-byte blocks
        sectors[23][560] = 3 // of them
        sectors[25][0] = 0x42
        var image = Data()
        for sector in sectors {
            if raw {
                image += [0] + [UInt8](repeating: 0xFF, count: 10) + [0, 0, 2, 0, 1]
                image += sector
                image += [UInt8](repeating: 0xEE, count: 288)
            } else {
                image += sector
            }
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: UUID().uuidString)
        try image.write(to: url)
        return url
    }

    @Test(arguments: [false, true])
    func cutsTheBootTrackAndTheIntelSystemOutOfACD(raw: Bool) throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = try disc(raw: raw)
        let layout = try BeOSMedia.inspect(url)
        #expect(layout.bootSectors == 20)
        #expect(layout.systemSector == 23)
        #expect(layout.volumeName == "Test")
        let boot = directory.appending(path: "boot.iso"), system = directory.appending(path: "system.img")
        try BeOSMedia.extract(from: url, disc: boot, system: system)
        #expect(try Data(contentsOf: boot).count == 20 * 2048)
        let files = try Data(contentsOf: system)
        #expect(files.count == 3 * 2048)
        #expect(files[2 * 2048] == 0x42)
    }

    @Test func turnsDownADiscWithoutASystemForIntel() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = try disc(raw: false, bigEndian: true)
        #expect(throws: BeOSMedia.MediaError.noIntelSystem) { try BeOSMedia.inspect(url) }
    }

    @Test func partitionsADiskAndTellsWhenBeOSIsOnIt() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "disk.img")
        try Data(count: 4 << 20).write(to: url)
        try BeOSMedia.partition(diskAt: url)
        var data = try Data(contentsOf: url)
        #expect(data.count == 4 << 20)
        #expect([data[446], data[450], data[510], data[511]] == [0x80, 0xEB, 0x55, 0xAA])
        // It starts at sector 2048 and takes what is left.
        #expect(Array(data[454..<462]) == [0, 8, 0, 0, 0, 0x18, 0, 0])
        #expect(!BeOSMedia.isInstalled(onDiskAt: url))
        data[(1 << 20) + 510] = 0x55
        data[(1 << 20) + 511] = 0xAA
        data.replaceSubrange((1 << 20) + 544..<(1 << 20) + 552, with: Array("1SFBEGIB".utf8))
        try data.write(to: url)
        #expect(BeOSMedia.isInstalled(onDiskAt: url))
    }
}
