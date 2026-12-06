import SwiftUI
import UniformTypeIdentifiers
import VMCore

/// Files and folders dragged from the Finder onto a running machine's window land on the guest's
/// desktop. They travel the way `tctl cp` sends them, so every guest that `tctl cp` reaches gets them.
@MainActor
enum GuestDrop {
    /// Whether `machine` can take dropped files now.
    static func accepts(_ machine: VirtualMachine) -> Bool {
        machine.state == .running && machine.activity == nil
    }

    /// Reads the dropped items and sends the files among them. Returns whether the drop is taken.
    static func handle(_ providers: [NSItemProvider], for machine: VirtualMachine) -> Bool {
        guard accepts(machine) else { return false }
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }
        Task {
            var urls: [URL] = []
            for provider in fileProviders {
                if let url = await fileURL(from: provider) { urls.append(url) }
            }
            guard !urls.isEmpty else { return }
            await send(urls, to: machine)
        }
        return true
    }

    private static func fileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    /// Copies each file to the guest's desktop with the app's own `tctl`, which answers through the app.
    private static func send(_ urls: [URL], to machine: VirtualMachine) async {
        let tctl = Bundle.main.bundleURL.appending(path: "Contents/Helpers/tctl")
        let target = machine.configuration.ssh.alias
        let failures: [String] = await Task.detached {
            var failures: [String] = []
            for url in urls {
                let process = Process()
                process.executableURL = tctl
                process.arguments = ["cp", url.path, "\(target):Desktop/"]
                let errors = Pipe()
                process.standardError = errors
                process.standardOutput = FileHandle.nullDevice
                process.standardInput = FileHandle.nullDevice
                do {
                    try process.run()
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                    continue
                }
                let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                process.waitUntilExit()
                if process.terminationStatus != 0 {
                    let reason = message.trimmingCharacters(in: .whitespacesAndNewlines)
                        .replacingOccurrences(of: "tctl: ", with: "")
                    failures.append("\(url.lastPathComponent): \(reason)")
                }
            }
            return failures
        }.value
        guard !failures.isEmpty else { return }
        machine.lastError = VMErrorInfo(
            title: String(localized: "Couldn't copy to the desktop of “\(machine.name)”"),
            message: failures.joined(separator: "\n")
        )
    }
}
