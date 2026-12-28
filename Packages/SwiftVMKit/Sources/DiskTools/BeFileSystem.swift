import Foundation

/// Just enough of the Be File System, as an Intel BeOS writes it, to add one small file to a volume
/// that isn't in use. BeOS keeps the settings of its drivers in files, and macOS can't mount its disks.
///
/// Every check comes before the first write: a volume laid out otherwise is left as it was.
struct BeFileSystem {
    struct Unsupported: Error {}

    private struct BlockRun: Equatable {
        var group: Int
        var start: Int
        var length: Int
    }

    private let handle: FileHandle
    private let blockSize: Int
    private let blockCount: Int
    private let usedBlocks: Int
    private let inodeSize: Int
    private let groupShift: Int
    private let bitmapBlocks: Int
    private let root: BlockRun

    private static let superblock = 512
    private static let inodeMagic: UInt64 = 0x3BBE_0AD9
    private static let treeMagic: UInt64 = 0x69F6_C2E8
    private static let clean: UInt64 = 0x434C_454E
    /// Where an inode's small attributes start, its name among them.
    private static let smallData = 232

    private init(handle: FileHandle) throws {
        self.handle = handle
        let head = try Self.read(handle, at: Self.superblock, count: 132)
        guard Array(head[32..<40]) == BeOSMedia.magic, Self.number(head, 84, 4) == Self.clean,
              // Nothing left in the journal to replay over what is written here.
              Self.number(head, 96, 8) == Self.number(head, 104, 8)
        else { throw Unsupported() }
        blockSize = Int(Self.number(head, 40, 4))
        blockCount = Int(Self.number(head, 48, 8))
        usedBlocks = Int(Self.number(head, 56, 8))
        inodeSize = Int(Self.number(head, 64, 4))
        groupShift = Int(Self.number(head, 76, 4))
        bitmapBlocks = Int(Self.number(head, 72, 4)) * Int(Self.number(head, 80, 4))
        root = Self.run(head, 116)
        guard [1024, 2048, 4096, 8192].contains(blockSize), inodeSize == blockSize, (10...20).contains(groupShift),
              blockCount > 0, bitmapBlocks > 0, bitmapBlocks < 4096
        else { throw Unsupported() }
    }

    /// Adds the file `name` with `contents` to `directory`, as a copy of `template`, a file of the same
    /// name further down. A directory that already has one keeps it.
    static func add(_ name: String, contents: Data, to directory: [String], like template: [String], onVolume url: URL) throws {
        let handle = try FileHandle(forUpdating: url)
        defer { try? handle.close() }
        try BeFileSystem(handle: handle).add(name, contents: contents, to: directory, like: template)
    }

    private func add(_ name: String, contents: Data, to path: [String], like template: [String]) throws {
        var directory = block(of: root)
        for part in path { directory = try entry(part, in: directory) }
        var tree = try Tree(self, directory: directory)
        let key = Array(name.utf8)
        guard !tree.entries.contains(where: { $0.key == key }) else { return }
        var source = directory
        for part in template { source = try entry(part, in: source) }
        guard contents.count <= blockSize, template.last == name else { throw Unsupported() }

        var bitmap = try Self.read(handle, at: blockSize, count: bitmapBlocks * blockSize)
        var free: [Int] = []
        for index in (1 + bitmapBlocks)..<min(blockCount, bitmap.count * 8) where bitmap[index / 8] & (1 << (index % 8)) == 0 {
            free.append(index)
            bitmap[index / 8] |= 1 << (index % 8)
            if free.count == 2 { break }
        }
        guard free.count == 2 else { throw Unsupported() }
        let (inodeBlock, dataBlock) = (free[0], free[1])

        var inode = try inode(source)
        store(&inode, 4, run: blockRun(inodeBlock))
        store(&inode, 44, run: blockRun(directory))
        // No attributes of its own besides the small ones, and all its data in one block.
        inode.replaceSubrange(52..<60, with: repeatElement(0, count: 8))
        inode.replaceSubrange(72..<216, with: repeatElement(0, count: 144))
        store(&inode, 72, run: blockRun(dataBlock))
        store(&inode, 168, UInt64(blockSize), 8)
        store(&inode, 208, UInt64(contents.count), 8)
        dropChecksum(&inode)

        let position = tree.entries.firstIndex { key.lexicographicallyPrecedes($0.key) } ?? tree.entries.count
        tree.entries.insert((key, inodeBlock), at: position)
        let node = try tree.encoded()

        var data = [UInt8](contents)
        data += repeatElement(0, count: blockSize - data.count)
        try write(data, at: dataBlock * blockSize)
        try write(inode, at: inodeBlock * blockSize)
        try write(bitmap, at: blockSize)
        var used = [UInt8](repeating: 0, count: 8)
        store(&used, 0, UInt64(usedBlocks + 2), 8)
        try write(used, at: Self.superblock + 56)
        // Last, so that the name only ever leads to a whole file.
        try write(node, at: tree.offset)
    }

    /// BeOS's updates tell an unchanged file by its checksum, which this copy's contents don't have.
    private func dropChecksum(_ inode: inout [UInt8]) {
        var offset = Self.smallData
        while offset + 8 <= inode.count {
            let nameLength = Int(Self.number(inode, offset + 4, 2))
            let next = offset + 8 + nameLength + 3 + Int(Self.number(inode, offset + 6, 2)) + 1
            guard nameLength > 0, next <= inode.count else { return }
            if Array(inode[offset + 8..<offset + 8 + nameLength]) == Array("META:md4_checksum".utf8) {
                // It and what follows: an empty entry ends the list.
                inode.replaceSubrange(offset..., with: repeatElement(0, count: inode.count - offset))
                return
            }
            offset = next
        }
    }

    // MARK: Directories

    /// A directory small enough to have its names in one node.
    private struct Tree {
        var entries: [(key: [UInt8], value: Int)]
        /// Where the node is on the volume, and how long it is.
        let offset: Int
        let size: Int
        private let head: [UInt8]

        init(_ volume: BeFileSystem, directory: Int) throws {
            let inode = try volume.inode(directory)
            let header = try volume.stream(inode, at: 0, count: 32)
            guard BeFileSystem.number(header.bytes, 0, 4) == BeFileSystem.treeMagic else { throw Unsupported() }
            size = Int(BeFileSystem.number(header.bytes, 4, 4))
            guard size >= 512, size <= volume.blockSize else { throw Unsupported() }
            let found = try volume.stream(inode, at: Int(BeFileSystem.number(header.bytes, 16, 8)), count: size)
            let node = found.bytes
            offset = found.offset
            head = Array(node[0..<24])
            // A leaf has no overflow link.
            guard BeFileSystem.number(node, 16, 8) == UInt64.max else { throw Unsupported() }
            let count = Int(BeFileSystem.number(node, 24, 2))
            let length = Int(BeFileSystem.number(node, 26, 2))
            let lengths = (28 + length + 7) & ~7
            guard lengths + count * 10 <= size else { throw Unsupported() }
            var start = 0
            entries = []
            for index in 0..<count {
                let end = Int(BeFileSystem.number(node, lengths + index * 2, 2))
                guard end >= start, end <= length else { throw Unsupported() }
                let value = Int(BeFileSystem.number(node, lengths + count * 2 + index * 8, 8))
                entries.append((Array(node[28 + start..<28 + end]), value))
                start = end
            }
        }

        func encoded() throws -> [UInt8] {
            let keys = entries.flatMap(\.key)
            let lengths = (28 + keys.count + 7) & ~7
            guard lengths + entries.count * 10 <= size else { throw Unsupported() }
            var node = [UInt8](repeating: 0, count: size)
            node.replaceSubrange(0..<24, with: head)
            func store(_ value: Int, at offset: Int, _ count: Int) {
                for byte in 0..<count { node[offset + byte] = UInt8(truncatingIfNeeded: value >> (8 * byte)) }
            }
            store(entries.count, at: 24, 2)
            store(keys.count, at: 26, 2)
            node.replaceSubrange(28..<28 + keys.count, with: keys)
            var end = 0
            for (index, entry) in entries.enumerated() {
                end += entry.key.count
                store(end, at: lengths + index * 2, 2)
                store(entry.value, at: lengths + entries.count * 2 + index * 8, 8)
            }
            return node
        }
    }

    private func entry(_ name: String, in directory: Int) throws -> Int {
        let key = Array(name.utf8)
        guard let found = try Tree(self, directory: directory).entries.first(where: { $0.key == key }) else { throw Unsupported() }
        return found.value
    }

    // MARK: Blocks

    private func inode(_ block: Int) throws -> [UInt8] {
        guard block > 0, block < blockCount else { throw Unsupported() }
        let inode = try Self.read(handle, at: block * blockSize, count: inodeSize)
        guard Self.number(inode, 0, 4) == Self.inodeMagic else { throw Unsupported() }
        return inode
    }

    /// Bytes of a file's or directory's data, from the runs its inode lists itself. They don't cross blocks here.
    private func stream(_ inode: [UInt8], at position: Int, count: Int) throws -> (bytes: [UInt8], offset: Int) {
        var left = position
        guard position >= 0, position % blockSize + count <= blockSize else { throw Unsupported() }
        for index in 0..<12 {
            let run = Self.run(inode, 72 + index * 8)
            let length = run.length * blockSize
            if left < length {
                let offset = block(of: run) * blockSize + left
                return (try Self.read(handle, at: offset, count: count), offset)
            }
            left -= length
        }
        throw Unsupported()
    }

    private func block(of run: BlockRun) -> Int {
        (run.group << groupShift) + run.start
    }

    private func blockRun(_ block: Int) -> BlockRun {
        BlockRun(group: block >> groupShift, start: block & ((1 << groupShift) - 1), length: 1)
    }

    private static func run(_ bytes: [UInt8], _ offset: Int) -> BlockRun {
        BlockRun(group: Int(number(bytes, offset, 4)), start: Int(number(bytes, offset + 4, 2)), length: Int(number(bytes, offset + 6, 2)))
    }

    private func store(_ bytes: inout [UInt8], _ offset: Int, _ value: UInt64, _ count: Int) {
        for byte in 0..<count { bytes[offset + byte] = UInt8(truncatingIfNeeded: value >> (8 * byte)) }
    }

    private func store(_ bytes: inout [UInt8], _ offset: Int, run: BlockRun) {
        store(&bytes, offset, UInt64(run.group), 4)
        store(&bytes, offset + 4, UInt64(run.start), 2)
        store(&bytes, offset + 6, UInt64(run.length), 2)
    }

    private static func number(_ bytes: [UInt8], _ offset: Int, _ count: Int) -> UInt64 {
        (0..<count).reduce(0) { $0 | UInt64(bytes[offset + $1]) << (8 * $1) }
    }

    private static func read(_ handle: FileHandle, at offset: Int, count: Int) throws -> [UInt8] {
        try handle.seek(toOffset: UInt64(offset))
        guard let data = try handle.read(upToCount: count), data.count == count else { throw Unsupported() }
        return [UInt8](data)
    }

    private func write(_ bytes: [UInt8], at offset: Int) throws {
        try handle.seek(toOffset: UInt64(offset))
        try handle.write(contentsOf: bytes)
    }
}
