import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor private let finderServices = FinderServicesProvider()

    /// Answers the Copy Path (Cloud) lines in Finder's menu. macOS starts the app for them if needed.
    @MainActor
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = finderServices
    }

    /// The utilities keep working after the settings window is closed.
    /// Quit from the menu bar icon, the Dock, or with Command-Q.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// If this app turned the macOS Dock off, the Dock comes back when the app quits.
    /// Without this, quitting would leave the Mac with no Dock and no taskbar.
    func applicationWillTerminate(_ notification: Notification) {
        AppEnvironment.current?.taskbar.restoreDockForQuit()
    }

    /// Adds the bar switch to the menu of the app's own Dock icon. While the Apple Dock is in use
    /// the taskbar is gone, so this is one of the ways to bring it back.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        guard let taskbar = AppEnvironment.current?.taskbar else { return nil }
        let menu = NSMenu()
        let item = NSMenuItem(title: taskbar.barMode.switchTitle, action: #selector(switchBar), keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return menu
    }

    @MainActor @objc private func switchBar() {
        AppEnvironment.current?.taskbar.toggleBar()
    }
}
