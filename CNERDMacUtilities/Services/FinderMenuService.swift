import AppKit
import FinderSync
import Observation

/// Turns the Copy Path items in Finder's own right-click menu on and off.
///
/// The items come from the Finder extension inside this app (`CNERDFinderSync`). macOS keeps
/// extensions off until they are turned on, by the person in System Settings or with Apple's
/// `pluginkit` tool, which is what the switch uses. The menu then works even while this app is
/// not running.
@MainActor
@Observable
final class FinderMenuService {
    nonisolated static let extensionID = "ai.cnerd.MacUtilities.FinderSync"

    private(set) var isEnabled = false
    private(set) var message: String?

    private let settings: AppSettings

    init(settings: AppSettings) {
        self.settings = settings
        refresh()
    }

    func refresh() {
        let enabled = FIFinderSyncController.isExtensionEnabled
        if enabled != isEnabled { isEnabled = enabled }
    }

    /// The first time this version starts, the items go on, since that is why they were built.
    /// After that, the switch alone decides.
    func turnOnOnce() {
        guard !AppInfo.isRunningTests, !settings.finderCopyPathMenuSetUp else { return }
        settings.finderCopyPathMenuSetUp = true
        setEnabled(true)
    }

    func setEnabled(_ enabled: Bool) {
        message = nil
        let appex = Bundle.main.builtInPlugInsURL?.appendingPathComponent("CNERDFinderSync.appex")
        Task { [weak self] in
            let worked = await Task.detached {
                // Registers this copy's extension, then turns it on or off.
                if enabled, let appex { _ = Self.pluginkit(["-a", appex.path(percentEncoded: false)]) }
                return Self.pluginkit(["-e", enabled ? "use" : "ignore", "-i", Self.extensionID])
            }.value
            // macOS takes a moment to pass the change on to Finder.
            try? await Task.sleep(for: .milliseconds(600))
            guard let self else { return }
            self.refresh()
            if !worked || self.isEnabled != enabled {
                self.message = enabled
                    ? "macOS did not turn the menu items on. Turn on CNERD Mac Utilities under Finder extensions in System Settings."
                    : "macOS did not turn the menu items off. Turn off CNERD Mac Utilities under Finder extensions in System Settings."
            }
        }
    }

    /// Opens System Settings where Finder extensions are turned on and off.
    func openExtensionSettings() {
        FIFinderSyncController.showExtensionManagementInterface()
    }

    nonisolated private static func pluginkit(_ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}
