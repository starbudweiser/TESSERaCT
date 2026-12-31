import DiskTools
import Foundation
import GuestChannel
import Installers
import VMCore
import VZEngine

/// Operations on a machine's disks: making a copy of the machine, moving it, growing its disk and
/// keeping it compressed.
extension AppModel {
    /// A name for a copy of `machine` that nothing else uses: `Name copy`, `Name copy 2`, …
    func nameForCopy(of machine: VirtualMachine) -> String {
        let base = "\(machine.name) copy"
        var candidate = base
        var counter = 2
        while isNameTaken(candidate) {
            candidate = "\(base) \(counter)"
            counter += 1
        }
        return candidate
    }

    /// Makes a copy of a machine that is shut down. The copy is a machine of its own: it gets a new
    /// identifier, network card, address and SSH name, and shares disk space with the original for as long
    /// as their contents are the same.
    @discardableResult
    func duplicate(_ machine: VirtualMachine, named requestedName: String? = nil) async throws -> VirtualMachine {
        // One copy at a time. Each picks a name and an SSH alias that are free when it starts, and two
        // running side by side could pick the same.
        let previous = lastDuplication
        let duplication = Task {
            await previous?.value
            return try await performDuplicate(machine, named: requestedName)
        }
        lastDuplication = Task { _ = try? await duplication.value }
        return try await duplication.value
    }

    private func performDuplicate(_ machine: VirtualMachine, named requestedName: String?) async throws -> VirtualMachine {
        let name = requestedName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !name.isEmpty, isNameTaken(name) {
            throw VMError.invalidConfiguration("A virtual machine named “\(name)” already exists.")
        }
        return try await machine.whileStopped(.duplicating) {
            let copyName = name.isEmpty ? nameForCopy(of: machine) : name
            let alias = reserveAlias(for: copyName)
            defer { reservedAliases.remove(alias) }
            let configuration = machine.configuration.duplicated(name: copyName, sshAlias: alias)
            // Next to the original, wherever that is: on its disk the copy shares the original's space,
            // and on another one it would be written out in full.
            return try await makeCopy(of: machine.bundle, configuration: configuration, in: machine.bundle.url.deletingLastPathComponent())
        }
    }

    /// Makes a machine of its own from the disks and firmware in `source`, which is a machine's bundle
    /// or a template's: copies them into a new bundle, gives the copy what tells it from the original,
    /// and adds it to the library. Cancelling the task stops the copying, and leaves nothing behind.
    ///
    /// - Parameters:
    ///   - configuration: The copy's, with an identifier, a name and an SSH alias of its own.
    ///   - folder: Where to keep the copy. `nil` is the folder for new machines.
    ///   - diskCapacity: The size to grow the copy's disk to, which `configuration` has for it already.
    ///   - progress: Called with how far the copying has come, from 0 to 1, where it takes time.
    func makeCopy(
        of source: VMBundle, configuration: VMConfiguration, in folder: URL?, growingDiskTo diskCapacity: UInt64? = nil,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> VirtualMachine {
        let alias = configuration.ssh.alias
        let destination = try library.makeStagingBundleURL(in: folder)

        // On APFS this takes no time; on another file system it copies every byte of the disks.
        let copying = Task.detached(priority: .userInitiated) {
            let copy = try source.duplicate(
                to: destination, configuration: configuration, progress: progress, isCancelled: { Task.isCancelled }
            )
            do {
                if let diskCapacity, let disk = configuration.systemDisk {
                    try DiskService.growDisk(at: copy.diskURL(for: disk), format: disk.format, to: diskCapacity)
                    // The copy is as good with the space left over, should its volume not grow into it.
                    if configuration.os.family == .macOS {
                        _ = try? DiskService.growMacSystemVolume(at: copy.diskURL(for: disk), format: disk.format)
                    }
                }
                switch configuration.os.family {
                case .macOS:
                    try MacOSInstaller.assignNewMachineIdentifier(to: copy)
                case .linux where configuration.installation.attachesSeedImage:
                    // Without this the copy would come up with the original's host name and wait for
                    // a network card that isn't there.
                    if FileManager.default.fileExists(atPath: copy.seedImageURL.path) {
                        try CloudInitSeed.reissue(
                            at: copy.seedImageURL,
                            hostName: alias,
                            macAddress: configuration.networkInterfaces.first?.macAddress
                        )
                    }
                case .linux, .windows, .beos, .haiku:
                    // A new identifier is made when the copy first starts.
                    break
                }
            } catch {
                try? FileManager.default.removeItem(at: copy.url)
                throw error
            }
            return copy
        }
        let copy: VMBundle
        do {
            copy = try await withTaskCancellationHandler {
                try await copying.value
            } onCancel: {
                copying.cancel()
            }
            try Task.checkCancellation()
        } catch {
            library.discard(staged: VMBundle(url: destination))
            throw error
        }

        sshWriter.forgetHostKey(for: alias)
        do {
            return try addToLibrary(staged: copy)
        } catch {
            library.discard(staged: copy)
            throw error
        }
    }

    /// Duplicates a machine for a menu command. A failure is shown wherever the machine's errors are: in
    /// its own window if that is open, otherwise in the menu bar panel.
    func duplicateReportingErrors(_ machine: VirtualMachine) {
        Task {
            do {
                try await duplicate(machine)
            } catch {
                machine.lastError = VMErrorInfo(title: ErrorText.localized("Couldn't duplicate “\(machine.name)”"), message: error.localizedDescription)
            }
        }
    }

    /// Moves a machine that is shut down into `folder`, which may be on another disk: then its files
    /// are copied there, which takes a while, and can be called off with ``cancelMove(of:)``.
    func move(_ machine: VirtualMachine, to folder: URL) async throws {
        if moves[machine.id] != nil {
            throw VMError.busy(name: machine.name, .moving)
        }
        // A task of its own, so that the move can be called off whoever is waiting for it.
        let task = Task { try await library.move(machine, to: folder) }
        moves[machine.id] = task
        defer { moves[machine.id] = nil }
        try await task.value
    }

    /// Calls off a move that is still copying. The machine stays where it was.
    func cancelMove(of machine: VirtualMachine) {
        moves[machine.id]?.cancel()
    }

    func cancelMoves() {
        moves.values.forEach { $0.cancel() }
    }

    /// Moves a machine for a button in its settings. A failure is shown wherever the machine's errors are.
    func moveReportingErrors(_ machine: VirtualMachine, to folder: URL) {
        Task {
            do {
                try await move(machine, to: folder)
            } catch is CancellationError {
                // Called off by whoever started it.
            } catch {
                machine.lastError = VMErrorInfo(title: ErrorText.localized("Couldn't move “\(machine.name)”"), message: error.localizedDescription)
            }
        }
    }

    /// Takes a snapshot for a menu command, under the next free name.
    func takeSnapshotReportingErrors(of machine: VirtualMachine) {
        Task {
            do {
                try await machine.takeSnapshot()
            } catch {
                machine.lastError = VMErrorInfo(title: ErrorText.localized("Couldn't take a snapshot of “\(machine.name)”"), message: error.localizedDescription)
            }
        }
    }

    /// Grows the disk of a machine that is shut down. The guest has to grow its own partition into the new
    /// space; systems set up by TESSERaCT from a cloud image do that at their next start.
    ///
    /// A machine that runs on QEMU grows while it runs: the guest sees the new size at once and, with
    /// `extendGuest`, its partition and file system are grown into it through the guest tools. The result
    /// says what was done in the guest, or nothing for a machine that was shut down.
    @discardableResult
    func resizeDisk(of machine: VirtualMachine, to capacity: UInt64, extendGuest: Bool = true) async throws -> String? {
        if machine.state != .stopped {
            guard machine.canGrowDiskLive else {
                throw VMError.invalidConfiguration("The disk of “\(machine.name)” can only be made larger while it is shut down.")
            }
            try await machine.growSystemDiskLive(to: capacity)
            guard extendGuest else { return nil }
            return await extendGuestPartition(of: machine)
        }
        try await machine.whileStopped(.resizingDisk) {
            guard let disk = machine.configuration.systemDisk else {
                throw VMError.invalidConfiguration("“\(machine.name)” has no disk.")
            }
            guard capacity > disk.capacity else {
                throw VMError.invalidConfiguration(
                    "The disk is \(Formatting.bytes(disk.capacity)) already. A disk can grow, but it can't shrink."
                )
            }
            let url = machine.bundle.diskURL(for: disk)
            try await Task.detached(priority: .userInitiated) {
                try DiskService.growDisk(at: url, format: disk.format, to: capacity)
            }.value
            try machine.updateConfiguration { configuration in
                guard let index = configuration.disks.firstIndex(where: { $0.id == disk.id }) else { return }
                configuration.disks[index].capacity = capacity
            }
            guard machine.configuration.os.family == .macOS else { return }
            let format = disk.format
            let move = try await Task.detached(priority: .userInitiated) {
                try DiskService.growMacSystemVolume(at: url, format: format)
            }.value
            switch move {
            case .moved, .alreadyAtEnd:
                break
            case .notEnoughRoom(let needed):
                throw VMError.invalidConfiguration(ErrorText.localized(
                    "The disk is larger, but the startup volume didn't grow: moving the recovery system takes at least \(Formatting.bytes(needed)) of new space. Make the disk larger again."
                ))
            case .notAMacDisk:
                throw VMError.invalidConfiguration(ErrorText.localized(
                    "The disk is larger, but the startup volume didn't grow: the disk isn't laid out the way macOS makes it. Add a volume in the new space with Disk Utility."
                ))
            }
        }
        return machine.configuration.os.family == .macOS ? "The disk and the startup volume are larger." : nil
    }

    /// Grows C: into the space the disk gained. Windows puts its recovery partition right after C:, which
    /// stops C: from growing: it is removed, C: grown, and the recovery partition made again at the end.
    private static let windowsExtendScript = #"""
$ErrorActionPreference = 'Stop'
Update-HostStorageCache
$c = Get-Partition -DriveLetter C
$max = (Get-PartitionSupportedSize -DriveLetter C).SizeMax
if ($max -gt $c.Size + 1MB) {
    Resize-Partition -DriveLetter C -Size $max
    'extended'
} else {
    $end = $c.Offset + $c.Size
    $next = Get-Partition -DiskNumber $c.DiskNumber | Where-Object { $_.Offset -ge $end } | Sort-Object Offset | Select-Object -First 1
    if ($next -and $next.Type -eq 'Recovery') {
        reagentc /disable | Out-Null
        Remove-Partition -DiskNumber $c.DiskNumber -PartitionNumber $next.PartitionNumber -Confirm:$false
        $max = (Get-PartitionSupportedSize -DriveLetter C).SizeMax
        if ($max -le $c.Size + 1MB) { reagentc /enable | Out-Null; 'blocked' } else {
            Resize-Partition -DriveLetter C -Size ($max - 1GB)
            $r = New-Partition -DiskNumber $c.DiskNumber -UseMaximumSize
            $r | Format-Volume -FileSystem NTFS -NewFileSystemLabel 'Recovery' -Confirm:$false | Out-Null
            "select disk $($c.DiskNumber)", "select partition $($r.PartitionNumber)", 'remove', 'set id=de94bba4-06d1-4d40-a16a-bfd50179d6ac override', 'gpt attributes=0x8000000000000001' | diskpart | Out-Null
            reagentc /enable | Out-Null
            'extended'
        }
    } else { 'blocked' }
}
"""#

    /// Grows the guest's last partition and its file system into the space a disk has gained, through the
    /// guest tools. Says in a sentence what happened: it never throws, because the disk has grown already.
    func extendGuestPartition(of machine: VirtualMachine) async -> String {
        let job: GuestJob
        switch machine.configuration.os.family {
        case .windows:
            let script = Self.windowsExtendScript
            job = .exec(.init(arguments: ["powershell", "-NoProfile", "-NonInteractive", "-Command", script], user: "root"))
        case .linux:
            let script = "src=$(findmnt -n -o SOURCE /); disk=/dev/$(lsblk -no PKNAME \"$src\"); part=$(cat /sys/class/block/$(basename \"$src\")/partition); "
                + "growpart \"$disk\" \"$part\" >/dev/null 2>&1; case $(findmnt -n -o FSTYPE /) in ext*) resize2fs \"$src\" >/dev/null 2>&1;; xfs) xfs_growfs / >/dev/null 2>&1;; btrfs) btrfs filesystem resize max / >/dev/null 2>&1;; esac; echo extended"
            job = .exec(.init(arguments: ["sh", "-c", script], user: "root"))
        default:
            return "The disk is larger. Shut the Mac down and make the disk larger again to grow its startup volume."
        }
        do {
            let output = try await machine.collect(job, patience: 120)
            let text = String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if text.hasSuffix("extended") { return "The disk and the guest's system partition are larger." }
            if text.hasSuffix("blocked") {
                return "The disk is larger, but the system partition can't grow: a partition that isn't the recovery one sits right after it. Move or delete it in the guest."
            }
            return "The disk is larger. The guest answered: \(text.isEmpty ? "nothing" : text)"
        } catch {
            return "The disk is larger. Its partition wasn't grown (\(error.localizedDescription)): grow it in the guest."
        }
    }

    /// Keeps the disk of a machine that is shut down compressed, or as an ASIF image again. Everything
    /// on the disk is written out anew, which takes a while, and can be called off with
    /// ``cancelConversions()``: the machine goes by its old disk until the new one is whole. The
    /// machine's snapshots stay as they are: going back to one brings back the disk it was taken with,
    /// in the format it had.
    func setDiskCompression(of machine: VirtualMachine, enabled: Bool) async throws {
        if conversions[machine.id] != nil {
            throw VMError.busy(name: machine.name, .convertingDisk)
        }
        // A task of its own, so that the conversion can be called off whoever is waiting for it.
        let task = Task { try await convertDisk(of: machine, compressed: enabled) }
        conversions[machine.id] = task
        defer { conversions[machine.id] = nil }
        try await task.value
    }

    /// Calls off the conversions that are still writing. Each machine keeps the disk it had.
    func cancelConversions() {
        conversions.values.forEach { $0.cancel() }
    }

    /// Calls off the conversion of one machine's disk.
    func cancelConversion(of machine: VirtualMachine) {
        conversions[machine.id]?.cancel()
    }

    /// Converts a machine's disk for a button in its settings. A failure is shown wherever the machine's
    /// errors are.
    func setDiskCompressionReportingErrors(of machine: VirtualMachine, enabled: Bool) {
        Task {
            do {
                try await setDiskCompression(of: machine, enabled: enabled)
            } catch is CancellationError {
                // Called off by whoever started it.
            } catch {
                machine.lastError = VMErrorInfo(
                    title: enabled ? ErrorText.localized("Couldn't compress the disk of “\(machine.name)”") : ErrorText.localized("Couldn't turn off compression for “\(machine.name)”"),
                    message: error.localizedDescription
                )
            }
        }
    }

    /// The machines whose disk is being converted, which like a move can take a long time.
    var machinesBeingConverted: [VirtualMachine] {
        library.machines.filter { conversions[$0.id] != nil }
    }

    private func convertDisk(of machine: VirtualMachine, compressed: Bool) async throws {
        try await machine.whileStopped(.convertingDisk) {
            guard let disk = machine.configuration.systemDisk else {
                throw VMError.invalidConfiguration("“\(machine.name)” has no disk.")
            }
            // Back to Apple's format, whatever the disk was made as: that takes up only what it holds,
            // on any file system, as a raw image only does on APFS. QEMU reads no format of Apple's.
            let format: DiskConfiguration.Format = compressed ? .compressed : machine.configuration.uncompressedDiskFormat
            // On is for a disk that isn't compressed yet, off for one that is. Anything else is as asked already.
            guard compressed ? disk.format != .compressed : disk.format == .compressed else { return }
            guard machine.configuration.supportsDiskCompression else {
                throw VMError.invalidConfiguration("Only the disk of a Linux or Windows virtual machine can be kept compressed.")
            }
            var converted = disk
            converted.format = format
            converted.fileName = compressed ? "disk.\(CompressedDisk.fileExtension)" : format == .raw ? "disk.img" : "disk.asif"
            let bundle = machine.bundle
            let source = bundle.diskURL(for: disk)
            let destination = bundle.diskURL(for: converted)
            // Under a name of its own until it is whole, so that what a crash leaves behind is never
            // taken for the disk.
            let unfinished = bundle.url.appending(path: ".converting-\(converted.fileName)")
            try? FileManager.default.removeItem(at: unfinished)
            let converting = Task.detached(priority: .userInitiated) {
                try DiskService.convertDisk(
                    at: source, format: disk.format, to: unfinished, format: format,
                    progress: { fraction in Task { @MainActor in machine.reportProgress(fraction, of: .convertingDisk) } },
                    isCancelled: { Task.isCancelled }
                )
            }
            try await withTaskCancellationHandler {
                try await converting.value
            } onCancel: {
                converting.cancel()
            }
            do {
                try Task.checkCancellation()
                try? FileManager.default.removeItem(at: destination)
                try FileManager.default.moveItem(at: unfinished, to: destination)
                try machine.updateConfiguration { configuration in
                    guard let index = configuration.disks.firstIndex(where: { $0.id == disk.id }) else { return }
                    configuration.disks[index] = converted
                }
            } catch {
                try? FileManager.default.removeItem(at: unfinished)
                try? FileManager.default.removeItem(at: destination)
                throw error
            }
            // Only now that the machine goes by the new disk.
            try? FileManager.default.removeItem(at: source)
            machine.refreshDiskUsage()
        }
    }
}
