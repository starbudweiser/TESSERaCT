import AppKit

/// The menu bar item of a `MenuBarExtra` opens its panel for the left button only. This has the right
/// button open it too.
@MainActor
enum MenuBarRightClick {
    private static var monitor: Any?

    static func install() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { event in
            // A local monitor is called on the main thread; the event doesn't leave it.
            nonisolated(unsafe) let click = event
            let isOnTheItem = MainActor.assumeIsolated {
                guard let window = click.window, window.className.contains("StatusBar"),
                      let button = button(in: window.contentView) else { return false }
                button.performClick(nil)
                return true
            }
            return isOnTheItem ? nil : event
        }
    }

    private static func button(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let button = view as? NSStatusBarButton { return button }
        return view.subviews.lazy.compactMap { self.button(in: $0) }.first
    }
}
