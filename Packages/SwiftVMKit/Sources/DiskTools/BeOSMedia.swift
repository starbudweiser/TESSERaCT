import Foundation
import VMCore

/// What TESSERaCT needs of a BeOS 5 CD, and of the disk BeOS is installed on.
///
/// Such a CD has three tracks: a small ISO 9660 one with the boot floppy, and BeOS itself for Intel and
/// for PowerPC, each as a Be File System of its own. QEMU shows a disc as a single track, where the boot
/// loader finds nothing to start. So the machine gets the first track as its CD, and the Intel file
/// system as a second disk.
public enum BeOSMedia {
    public enum MediaError: Error, LocalizedError, Equatable {
        case notACD
        case noIntelSystem

        public var errorDescription: String? {
            switch self {
            case .notACD:
                ErrorText.localized("This file isn't a CD image TESSERaCT can read. Choose an ISO, Toast, BIN or IMG image of the whole BeOS 5 CD.")
            case .noIntelSystem:
                ErrorText.localized("There is no BeOS for Intel processors on this disc. Choose the BeOS 5 CD for x86.")
            }
        }
    }

    /// Where things are on a CD image.
    public struct Layout: Sendable, Equatable {
        /// How long a sector of the file is: 2048 bytes of data, or 2352 as the drive read them.
        public var sectorSize: Int
        /// The sectors of the ISO 9660 track.
        public var bootSectors: Int
        /// The sector the Intel system's file system starts at, and how many it takes.
        public var systemSector: Int
        public var systemSectors: Int
        /// The name of that file system, `BeOS 5 Pro Edition` for one.
        public var volumeName: String

        var dataOffset: Int { sectorSize == 2352 ? 16 : 0 }
    }

    static let dataLength = 2048
    /// The superblock of a Be File System starts 512 bytes into its partition. Its magic number and byte
    /// order, as an Intel one has them, are 32 bytes into it.
    static let superblockOffset = 512
    static let magic = Array("1SFBEGIB".utf8)

    public static func inspect(_ url: URL) throws -> Layout {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let length = try handle.seekToEnd()
        try handle.seek(toOffset: 0)
        let head = [UInt8](try handle.read(upToCount: 16) ?? Data())
        let isRaw = head == [0] + [UInt8](repeating: 0xFF, count: 10) + [0] + head.suffix(4) && head.count == 16
        var layout = Layout(sectorSize: isRaw ? 2352 : 2048, bootSectors: 0, systemSector: 0, systemSectors: 0, volumeName: "")
        let count = Int(length) / layout.sectorSize

        try handle.seek(toOffset: UInt64(16 * layout.sectorSize + layout.dataOffset))
        let descriptor = [UInt8](try handle.read(upToCount: dataLength) ?? Data())
        guard descriptor.count == dataLength, Array(descriptor[1..<6]) == Array("CD001".utf8) else { throw MediaError.notACD }
        layout.bootSectors = min(Int(littleEndian(descriptor, at: 80, bytes: 4)), count)

        let chunk = 2048
        var first = layout.bootSectors
        while first < count {
            try Task.checkCancellation()
            try handle.seek(toOffset: UInt64(first * layout.sectorSize))
            guard let data = try handle.read(upToCount: chunk * layout.sectorSize), !data.isEmpty else { break }
            let sectors = data.count / layout.sectorSize
            let found = data.withUnsafeBytes { bytes -> Int? in
                (0..<sectors).first { index in
                    let start = index * layout.sectorSize + layout.dataOffset + superblockOffset + 32
                    return bytes[start..<start + magic.count].elementsEqual(magic)
                }
            }
            if let found {
                layout.systemSector = first + found
                try handle.seek(toOffset: UInt64(layout.systemSector * layout.sectorSize + layout.dataOffset))
                let sector = [UInt8](try handle.read(upToCount: dataLength) ?? Data())
                guard sector.count == dataLength else { break }
                let blockSize = littleEndian(sector, at: superblockOffset + 40, bytes: 4)
                let blocks = littleEndian(sector, at: superblockOffset + 48, bytes: 8)
                let (size, overflows) = blockSize.multipliedReportingOverflow(by: blocks)
                guard !overflows, size > 0, size % UInt64(dataLength) == 0,
                      size / UInt64(dataLength) <= UInt64(count - layout.systemSector)
                else { throw MediaError.noIntelSystem }
                layout.systemSectors = Int(size) / dataLength
                let name = sector[superblockOffset..<superblockOffset + 32].prefix { $0 != 0 }
                layout.volumeName = String(decoding: name, as: UTF8.self)
                return layout
            }
            first += sectors
        }
        throw MediaError.noIntelSystem
    }

    /// The screen BeOS starts with. It has no driver for the emulated card, and its own VESA one is
    /// off until a settings file names a mode: without it, 640 by 480 in grey. It draws in 16 bits at most,
    /// and its desktop only fills the classic 4:3 and 5:4 sizes: with a wider one it stays 640 by 480 in a corner.
    static let displayMode = "mode 1600 1200 16\n"

    /// Writes the CD the machine starts from to `disc` and BeOS's files to `system`, set to start in
    /// colour. Its installer takes that setting along.
    public static func extract(from url: URL, disc: URL, system: URL) throws {
        let layout = try inspect(url)
        try copy(url, layout: layout, from: 0, count: layout.bootSectors, to: disc)
        try copy(url, layout: layout, from: layout.systemSector, count: layout.systemSectors, to: system)
        setDisplayMode(onVolume: system)
    }

    static func setDisplayMode(onVolume url: URL) {
        // A CD whose files are laid out otherwise still installs, in grey.
        try? BeFileSystem.add(
            "vesa", contents: Data(displayMode.utf8), to: ["home", "config", "settings", "kernel", "drivers"],
            like: ["sample", "vesa"], onVolume: url)
    }

    private static func copy(_ url: URL, layout: Layout, from first: Int, count: Int, to destination: URL) throws {
        let source = try FileHandle(forReadingFrom: url)
        defer { try? source.close() }
        try Data().write(to: destination)
        let target = try FileHandle(forWritingTo: destination)
        defer { try? target.close() }
        try source.seek(toOffset: UInt64(first * layout.sectorSize))
        var left = count
        while left > 0 {
            try Task.checkCancellation()
            let sectors = min(left, 1024)
            guard let data = try source.read(upToCount: sectors * layout.sectorSize), data.count == sectors * layout.sectorSize else {
                throw MediaError.notACD
            }
            if layout.sectorSize == dataLength {
                try target.write(contentsOf: data)
            } else {
                var plain = Data(capacity: sectors * dataLength)
                for index in 0..<sectors {
                    let start = data.startIndex + index * layout.sectorSize + layout.dataOffset
                    plain.append(data[start..<start + dataLength])
                }
                try target.write(contentsOf: plain)
            }
            left -= sectors
        }
    }

    private static func littleEndian(_ bytes: [UInt8], at offset: Int, bytes count: Int) -> UInt64 {
        (0..<count).reduce(0) { $0 | UInt64(bytes[offset + $1]) << (8 * $1) }
    }

    // MARK: The disk

    /// The sector BeOS's partition starts at.
    static let partitionStart: UInt32 = 2048
    /// Be's number for its file system in a partition table.
    static let partitionType: UInt8 = 0xEB

    /// The boot sector's code: it moves itself out of the way, finds the active partition and starts
    /// that one's own boot sector, reading it by its sector number (INT 13h, AH=42h).
    private static let bootCode: [UInt8] = [
        0xFA, 0x31, 0xC0, 0x8E, 0xD0, 0xBC, 0x00, 0x7C, 0x8E, 0xD8, 0x8E, 0xC0, 0xFB, 0xFC, 0xBE, 0x00,
        0x7C, 0xBF, 0x00, 0x06, 0xB9, 0x00, 0x02, 0xF3, 0xA4, 0xEA, 0x1E, 0x06, 0x00, 0x00, 0xBE, 0xBE,
        0x07, 0xB9, 0x04, 0x00, 0xF6, 0x04, 0x80, 0x75, 0x07, 0x83, 0xC6, 0x10, 0xE2, 0xF6, 0xCD, 0x18,
        0x66, 0x8B, 0x44, 0x08, 0x66, 0xA3, 0x5A, 0x06, 0x56, 0xBE, 0x52, 0x06, 0xB4, 0x42, 0xCD, 0x13,
        0x5E, 0x72, 0x0D, 0x81, 0x3E, 0xFE, 0x7D, 0x55, 0xAA, 0x75, 0x05, 0xEA, 0x00, 0x7C, 0x00, 0x00,
        0xCD, 0x18, 0x10, 0x00, 0x01, 0x00, 0x00, 0x7C, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0x00, 0x00,
    ]

    /// Gives the empty raw disk at `url` a partition table with one active partition for BeOS. BeOS's
    /// installer offers to initialize it, and has no partitioning to ask anyone to do.
    public static func partition(diskAt url: URL) throws {
        let handle = try FileHandle(forUpdating: url)
        defer { try? handle.close() }
        let sectors = UInt32(clamping: try handle.seekToEnd() / 512)
        var record = bootCode + [UInt8](repeating: 0, count: 512 - bootCode.count)
        // No cylinder, head and sector: what reads this disk goes by the sector numbers.
        var entry: [UInt8] = [0x80, 0xFE, 0xFF, 0xFF, partitionType, 0xFE, 0xFF, 0xFF]
        for value in [partitionStart, sectors - partitionStart] {
            entry += (0..<4).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) }
        }
        record.replaceSubrange(446..<462, with: entry)
        record[510] = 0x55
        record[511] = 0xAA
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: record)
    }

    /// Whether BeOS has been installed on the disk at `url`: its partition holds a file system with a
    /// boot sector, which the installer writes once the files are there.
    public static func isInstalled(onDiskAt url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: UInt64(partitionStart) * 512)) != nil,
              let data = try? handle.read(upToCount: 1024), data.count == 1024
        else { return false }
        let bytes = [UInt8](data)
        return bytes[510] == 0x55 && bytes[511] == 0xAA && Array(bytes[544..<552]) == magic
    }
}
