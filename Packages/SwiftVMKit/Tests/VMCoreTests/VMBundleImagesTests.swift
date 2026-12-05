import DiskImageKit
import Foundation
import Testing
@testable import VMCore

@Suite struct VMBundleImagesTests {
    @Test func theSizeOfAnASIFDiskIsWhatItsImageHolds() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "tctl-bundle-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let bundle = VMBundle(url: folder)
        _ = try DiskImage(creating: .asif(url: folder.appending(path: "disk.img"), blockCount: (1 << 30) / 512, blockSize: .bytes512))

        // As an old snapshot can have it: listed as raw, and twice the size of the image.
        let disk = DiskConfiguration(fileName: "disk.img", capacity: 2 << 30, format: .raw)
        let configuration = VMConfiguration(name: "Mac", os: GuestOS(family: .macOS), cpuCount: 2, memorySize: 4 << 30, disks: [disk])
        let found = bundle.matchingImages(configuration).disks[0]
        #expect(found.format == .asif)
        #expect(found.capacity == 1 << 30)
    }
}
