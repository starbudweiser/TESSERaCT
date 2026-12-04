import Foundation
import VMCore
import zlib

/// Lets a Mac's startup volume use the space its disk has gained.
///
/// The recovery system sits right behind the startup volume, so macOS can't grow the volume past it.
/// With the machine shut down, the recovery partition is moved to the end of the disk and the GUID
/// partition table is rewritten to say so. The container in front of it can then be grown.
extension DiskService {
    public enum RecoveryMove: Equatable, Sendable {
        case moved
        /// There is nothing behind the recovery partition to give to the startup volume.
        case alreadyAtEnd
        /// The disk gained less than the recovery partition's own size: it can't be moved without
        /// being written over itself.
        case notEnoughRoom(needed: UInt64)
        /// Not a disk laid out as a Mac's: a container with its recovery partition last.
        case notAMacDisk
    }

    /// Moves the recovery partition of the Mac disk at `url` to its end and grows the startup container
    /// into the space in front of it. The machine must be shut down. The disk is cloned first, and put
    /// back if anything goes wrong.
    @discardableResult
    public static func growMacSystemVolume(at url: URL, format: DiskConfiguration.Format) throws -> RecoveryMove {
        let format = format == .raw && VMBundle.isASIF(url) ? .asif : format
        guard format != .compressed else { return .notAMacDisk }
        let size = try capacity(of: url, format: format)
        let backup = url.appendingPathExtension("before-growing")
        try? FileManager.default.removeItem(at: backup)
        try FileManager.default.copyItem(at: url, to: backup)
        do {
            let device = try attach(url, size: size, readOnly: false)
            let result: RecoveryMove
            do {
                let descriptor = open("/dev/r\(device)", O_RDWR)
                guard descriptor >= 0 else {
                    throw DiskError.io("Couldn't open \(url.lastPathComponent): \(String(cString: strerror(errno)))")
                }
                do {
                    defer { close(descriptor) }
                    result = try moveRecoveryToEnd(of: descriptor, size: size)
                }
            } catch {
                detach(device)
                throw error
            }
            guard detach(device) else { throw DiskError.io("The system didn't let go of \(url.lastPathComponent).") }
            if result == .moved {
                try growContainer(at: url, size: size)
            }
            try FileManager.default.removeItem(at: backup)
            return result
        } catch {
            _ = try? FileManager.default.replaceItemAt(url, withItemAt: backup)
            throw error
        }
    }

    /// Grows the container that is right before the recovery partition. The system reads the partition
    /// table when it attaches a disk, so the disk is attached anew.
    private static func growContainer(at url: URL, size: UInt64) throws {
        let device = try attach(url, size: size, readOnly: false)
        defer { detach(device) }
        let descriptor = open("/dev/r\(device)", O_RDONLY)
        guard descriptor >= 0 else { throw DiskError.io("Couldn't read \(url.lastPathComponent).") }
        let table: PartitionTable?
        do {
            defer { close(descriptor) }
            table = try PartitionTable(reading: descriptor, size: size)
        }
        guard let index = table?.macContainerIndex else { return }
        try ProcessRunner.run("/usr/sbin/diskutil", ["apfs", "resizeContainer", "\(device)s\(index + 1)", "0"])
    }

    /// Does the move on an open disk, or on a raw image.
    static func moveRecoveryToEnd(of descriptor: Int32, size: UInt64) throws -> RecoveryMove {
        guard var table = try PartitionTable(reading: descriptor, size: size), let container = table.macContainerIndex else {
            return .notAMacDisk
        }
        let recovery = container + 1
        let sector = PartitionTable.sector
        let length = table.last(recovery) - table.first(recovery) + 1
        // The last sector a partition can have, once the table's copy is at the end of the disk.
        let lastUsable = size / sector - table.entrySectors - 2
        let start = (lastUsable + 1 - length) / PartitionTable.alignment * PartitionTable.alignment
        guard start > table.first(recovery) else { return .alreadyAtEnd }
        guard start > table.last(recovery) else { return .notEnoughRoom(needed: (length + PartitionTable.alignment) * sector) }

        // The partition is copied to free space and checked before the table points to it: until the
        // table is written, the disk is as it was.
        let chunk: UInt64 = 8192
        var done: UInt64 = 0
        while done < length {
            let count = Int(min(chunk, length - done) * sector)
            let data = try read(descriptor, at: (table.first(recovery) + done) * sector, count: count)
            let target = (start + done) * sector
            if try read(descriptor, at: target, count: count) != data {
                try write(descriptor, data, at: target)
                guard try read(descriptor, at: target, count: count) == data else {
                    throw DiskError.io("The copy of the recovery partition doesn't match.")
                }
            }
            done += UInt64(count) / sector
        }
        try sync(descriptor)
        table.move(recovery, to: start)
        try table.write(to: descriptor, size: size)
        try sync(descriptor)
        return .moved
    }

    fileprivate static func read(_ descriptor: Int32, at offset: UInt64, count: Int) throws -> Data {
        var data = Data(count: count)
        let got = data.withUnsafeMutableBytes { pread(descriptor, $0.baseAddress, count, off_t(offset)) }
        guard got == count else { throw DiskError.io("Couldn't read the disk: \(String(cString: strerror(errno)))") }
        return data
    }

    fileprivate static func write(_ descriptor: Int32, _ data: Data, at offset: UInt64) throws {
        let put = data.withUnsafeBytes { pwrite(descriptor, $0.baseAddress, $0.count, off_t(offset)) }
        guard put == data.count else { throw DiskError.io("Couldn't write the disk: \(String(cString: strerror(errno)))") }
    }

    private static func sync(_ descriptor: Int32) throws {
        // A raw device has nothing to synchronize, and says so.
        guard fsync(descriptor) == 0 || errno == ENOTSUP || errno == ENOTTY || errno == EINVAL else {
            throw DiskError.io("Couldn't finish writing the disk: \(String(cString: strerror(errno)))")
        }
    }
}

/// A GUID partition table with 512-byte sectors, as far as moving one partition takes.
struct PartitionTable {
    static let sector: UInt64 = 512
    /// Partitions start on a mebibyte.
    static let alignment: UInt64 = 2048

    static let containerType = guid("7C3457EF-0000-11AA-AA11-00306543ECAC")
    static let recoveryType = guid("52637672-7900-11AA-AA11-00306543ECAC")

    private(set) var header: Data
    private(set) var entries: Data
    let entrySize: Int
    let entryCount: Int

    var entrySectors: UInt64 { (UInt64(entries.count) + Self.sector - 1) / Self.sector }

    /// Nothing when there is no whole table to be read.
    init?(reading descriptor: Int32, size: UInt64) throws {
        guard size >= 1 << 20 else { return nil }
        let block = try DiskService.read(descriptor, at: Self.sector, count: Int(Self.sector))
        guard block.prefix(8) == Data("EFI PART".utf8) else { return nil }
        let headerSize = Int(Self.number(block, 12, 4))
        guard headerSize >= 92, headerSize <= Int(Self.sector) else { return nil }
        var checked = Data(block.prefix(headerSize))
        Self.set(&checked, 16, 4, 0)
        guard UInt64(Self.checksum(checked)) == Self.number(block, 16, 4) else { return nil }
        let count = Int(Self.number(block, 80, 4))
        let width = Int(Self.number(block, 84, 4))
        guard count > 0, count <= 1024, width >= 128, width <= 1024 else { return nil }
        let bytes = count * width
        let rounded = (bytes + Int(Self.sector) - 1) / Int(Self.sector) * Int(Self.sector)
        let read = try DiskService.read(descriptor, at: Self.number(block, 72, 8) * Self.sector, count: rounded)
        let list = Data(read.prefix(bytes))
        guard UInt64(Self.checksum(list)) == Self.number(block, 88, 4) else { return nil }
        header = checked
        entries = list
        entrySize = width
        entryCount = count
    }

    func type(_ index: Int) -> Data { Data(entries[index * entrySize ..< index * entrySize + 16]) }
    func first(_ index: Int) -> UInt64 { Self.number(entries, index * entrySize + 32, 8) }
    func last(_ index: Int) -> UInt64 { Self.number(entries, index * entrySize + 40, 8) }

    /// The startup container of a Mac's disk: the one the recovery partition follows, both being the
    /// last two partitions, and in that order in the table and on the disk.
    var macContainerIndex: Int? {
        let used = (0 ..< entryCount).filter { type($0).contains { $0 != 0 } }
        guard used.count >= 2 else { return nil }
        let container = used[used.count - 2], recovery = used[used.count - 1]
        guard recovery == container + 1, type(container) == Self.containerType, type(recovery) == Self.recoveryType,
              first(recovery) > last(container), used.allSatisfy({ first($0) <= first(recovery) }) else { return nil }
        return container
    }

    mutating func move(_ index: Int, to start: UInt64) {
        let length = last(index) - first(index)
        Self.set(&entries, index * entrySize + 32, 8, start)
        Self.set(&entries, index * entrySize + 40, 8, start + length)
    }

    /// Writes the table for a disk of `size` bytes: its copy at the end first, then the one at the start,
    /// then the protective MBR.
    func write(to descriptor: Int32, size: UInt64) throws {
        let total = size / Self.sector
        let backupEntries = total - 1 - entrySectors
        var list = entries
        list.count = Int(entrySectors * Self.sector)

        func block(current: UInt64, other: UInt64, entriesAt: UInt64) -> Data {
            var block = header
            Self.set(&block, 16, 4, 0)
            Self.set(&block, 24, 8, current)
            Self.set(&block, 32, 8, other)
            Self.set(&block, 48, 8, backupEntries - 1)
            Self.set(&block, 72, 8, entriesAt)
            Self.set(&block, 88, 4, UInt64(Self.checksum(entries)))
            Self.set(&block, 16, 4, UInt64(Self.checksum(block)))
            block.count = Int(Self.sector)
            return block
        }

        try DiskService.write(descriptor, list, at: backupEntries * Self.sector)
        try DiskService.write(descriptor, block(current: total - 1, other: 1, entriesAt: backupEntries), at: (total - 1) * Self.sector)
        try DiskService.write(descriptor, list, at: 2 * Self.sector)
        try DiskService.write(descriptor, block(current: 1, other: total - 1, entriesAt: 2), at: Self.sector)

        var mbr = try DiskService.read(descriptor, at: 0, count: Int(Self.sector))
        if mbr[450] == 0xee {
            Self.set(&mbr, 458, 4, min(total - 1, UInt64(UInt32.max)))
            try DiskService.write(descriptor, mbr, at: 0)
        }
    }

    // MARK: Bytes

    static func number(_ data: Data, _ offset: Int, _ width: Int) -> UInt64 {
        (0 ..< width).reduce(0) { $0 | UInt64(data[data.startIndex + offset + $1]) << (8 * $1) }
    }

    static func set(_ data: inout Data, _ offset: Int, _ width: Int, _ value: UInt64) {
        for index in 0 ..< width {
            data[data.startIndex + offset + index] = UInt8(truncatingIfNeeded: value >> (8 * index))
        }
    }

    static func checksum(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { UInt32(truncatingIfNeeded: crc32(0, $0.bindMemory(to: UInt8.self).baseAddress, uInt($0.count))) }
    }

    /// A type's identifier as the table holds it: its first three groups are written backwards.
    static func guid(_ text: String) -> Data {
        var bytes = withUnsafeBytes(of: UUID(uuidString: text)!.uuid) { Array($0) }
        bytes[0 ..< 4].reverse()
        bytes[4 ..< 6].reverse()
        bytes[6 ..< 8].reverse()
        return Data(bytes)
    }
}
