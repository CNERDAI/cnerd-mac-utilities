import AppKit

extension Notification.Name {
    /// Posted when a chooser or message from `FrontModal` opens, and when it closes again.
    static let frontModalDidBegin = Notification.Name("ai.cnerd.MacUtilities.frontModalDidBegin")
    static let frontModalDidEnd = Notification.Name("ai.cnerd.MacUtilities.frontModalDidEnd")
}

/// Shows a file chooser or a message in front of the windows of every app.
///
/// The taskbar never takes the keyboard, so this app is usually in the background when a
/// taskbar menu opens a chooser. macOS (measured on 27.2.1) may turn down the request to come
/// forward, and the chooser then opens behind the windows of the app in front. So the window
/// is also raised above normal windows, where it shows whether or not this app came forward.
@MainActor
enum FrontModal {
    /// Above normal windows and above the taskbar, below menus.
    static let level: NSWindow.Level = .modalPanel

    /// Runs a file chooser (open or save) in front of everything.
    static func run(_ panel: NSSavePanel) -> NSApplication.ModalResponse {
        present(panel) { panel.runModal() }
    }

    /// Runs a message in front of everything.
    @discardableResult
    static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        present(alert.window) { alert.runModal() }
    }

    /// Raises a window above the windows of other apps.
    static func prepare(_ window: NSWindow) {
        window.level = level
        window.hidesOnDeactivate = false
    }

    /// Runs work on the next turn of the run loop, for example once a right-click menu has closed.
    ///
    /// The work is started by a timer and not by a `Task`. A `Task` on the main actor runs as a
    /// block of the main queue, and the main queue runs one block at a time. A chooser that is
    /// opened inside such a block keeps the main queue busy for as long as it is up, so every
    /// other task of this app would stand still until the chooser closes. A timer is not part
    /// of the main queue, so the rest of the app keeps going while the chooser waits.
    static func afterThisTurn(_ work: @escaping @MainActor () -> Void) {
        let timer = Timer(timeInterval: 0, repeats: false) { _ in
            MainActor.assumeIsolated { work() }
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    private static func present(_ window: NSWindow, run: () -> NSApplication.ModalResponse) -> NSApplication.ModalResponse {
        prepare(window)
        NSApp.activate()
        NotificationCenter.default.post(name: .frontModalDidBegin, object: nil)
        defer { NotificationCenter.default.post(name: .frontModalDidEnd, object: nil) }
        return run()
    }
}
