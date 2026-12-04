import AppKit

/// A launch that asks for nothing of whoever is at the Mac: for scripts and agents that need the app
/// running. Asked for with `--silent`, or by starting the app hidden (`open -g -j`).
///
/// A silent app has its menu bar item and answers `tctl`; it looks for no update, which could put a
/// window on the screen. It wakes as soon as someone uses it: the menu bar item, or opening the app.
@MainActor
final class SilentLaunch {
    static let shared = SilentLaunch()
    static let argument = "--silent"

    private(set) var isSilent = false
    private var observer: NSObjectProtocol?
    private var onWake: () -> Void = {}

    static func isRequested(arguments: [String], isHidden: Bool) -> Bool {
        isHidden || arguments.contains(argument)
    }

    /// Call once, when the app has launched. `onWake` is what waits for someone to be there: it runs
    /// at once after an ordinary launch.
    func start(onWake: @escaping () -> Void) {
        isSilent = Self.isRequested(arguments: CommandLine.arguments, isHidden: NSApp.isHidden)
        guard isSilent else { return onWake() }
        self.onWake = onWake
        // The menu bar item of a hidden app opens a panel that is never on the screen. Showing the app
        // again without bringing it forward puts nothing on the screen, as it has no window yet.
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didHideNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { NSApp.unhideWithoutActivation() }
        }
        NSApp.unhideWithoutActivation()
        // `open -j` may hide the app only after it has said that it launched.
        Task {
            try? await Task.sleep(for: .seconds(1))
            if isSilent, NSApp.isHidden { NSApp.unhideWithoutActivation() }
        }
    }

    func wake() {
        guard isSilent else { return }
        isSilent = false
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        onWake()
        onWake = {}
    }
}
