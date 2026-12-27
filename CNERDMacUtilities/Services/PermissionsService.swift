import AppKit
import ApplicationServices
import Observation

/// Deep links into macOS System Settings.
enum SystemSettingsPane: Sendable {
    case accessibility
    case automation
    case filesAndFolders
    case desktopAndDock

    var url: URL? {
        switch self {
        case .accessibility:
            URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")
        case .automation:
            URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Automation")
        case .filesAndFolders:
            URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_FilesAndFolders")
        case .desktopAndDock:
            URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")
        }
    }

    @MainActor
    func open() {
        guard let url else { return }
        NSWorkspace.shared.open(url)
    }
}

/// Tracks the macOS permissions the app depends on.
/// It never asks for a permission on its own. Requests only happen when the user clicks a button.
@MainActor
@Observable
final class PermissionsService {
    /// True when other apps' windows can be controlled: all of them, or at least some.
    private(set) var isAccessibilityTrusted: Bool
    private var statuses: [AppPermission: PermissionStatus] = [:]

    /// Reads the Desktop folder, which makes macOS ask the first time. Set by `AppEnvironment`.
    @ObservationIgnored var readDesktopFolder: (() -> Void)?

    @ObservationIgnored private let guide = PermissionGuide()
    @ObservationIgnored private var watched: AppPermission?
    @ObservationIgnored private var watchTimer: Timer?
    @ObservationIgnored private var watchDeadline: Date?

    init() {
        isAccessibilityTrusted = AXIsProcessTrusted()
        statuses[.accessibility] = Self.readAccessibility()
        // Event driven: check again whenever the user comes back to the app.
        NotificationCenter.default.observeOnMain(NSApplication.didBecomeActiveNotification) { [weak self] in
            self?.refresh()
        }
    }

    func status(of permission: AppPermission) -> PermissionStatus {
        statuses[permission] ?? .unknown
    }

    /// Reads every permission again. Never shows a macOS prompt.
    func refresh() {
        refreshAccessibility()
        refreshAutomation(.finderAutomation)
        refreshAutomation(.systemEvents)
    }

    // MARK: - Asking

    /// The one way every Allow button asks. macOS shows its own prompt only when it wants to: after
    /// a first refusal, or with an old approval in its list, it stays silent and tells the app
    /// nothing. So System Settings and this app's own instructions open whenever that can happen.
    func request(_ permission: AppPermission) {
        switch permission {
        case .accessibility:
            // Also puts the app in the Accessibility list the first time.
            Self.askForAccessibility()
            openSettings(for: permission)
        case .finderAutomation, .systemEvents:
            if status(of: permission) == .denied {
                openSettings(for: permission)
            } else {
                Task { await askForAutomation(permission) }
            }
        case .desktopFolder:
            if status(of: permission) == .denied {
                openSettings(for: permission)
            } else {
                readDesktopFolder?()
            }
        }
    }

    /// Opens the list in System Settings, with this app's instructions next to it unless the
    /// permission is already given. Also how a permission is taken away again.
    func openSettings(for permission: AppPermission) {
        permission.settingsPane.open()
        watch(permission)
        if status(of: permission) != .granted {
            guide.show(permission, permissions: self)
        }
    }

    // MARK: - Accessibility

    /// Re-reads the Accessibility permission and tells the rest of the app if it changed.
    func refreshAccessibility() {
        set(Self.readAccessibility(), for: .accessibility)
        let trusted = AXIsProcessTrusted()
        guard trusted != isAccessibilityTrusted else { return }
        isAccessibilityTrusted = trusted
        NotificationCenter.default.post(name: .accessibilityTrustDidChange, object: nil)
    }

    private static func readAccessibility() -> PermissionStatus {
        let trusted = AXIsProcessTrusted()
        guard trusted, #available(macOS 27.3, *) else {
            return AppPermission.accessibilityStatus(trusted: trusted, forAllApps: trusted)
        }
        // Since 27.3 the plain check is also true when only one app may be controlled.
        let options = [kAXTrustedCheckOptionTargetBundleIdentifier: kAXTrustedCheckTargetAllApplications] as CFDictionary
        return AppPermission.accessibilityStatus(trusted: true, forAllApps: AXIsProcessTrustedWithOptions(options))
    }

    private static func askForAccessibility() {
        // The literal is the value of kAXTrustedCheckOptionPrompt.
        let prompt = "AXTrustedCheckOptionPrompt" as CFString
        var options: [CFString: Any] = [prompt: true]
        if #available(macOS 27.3, *) {
            options[kAXTrustedCheckOptionTargetBundleIdentifier] = kAXTrustedCheckTargetAllApplications
        }
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    // MARK: - Automation

    private func refreshAutomation(_ permission: AppPermission) {
        guard let target = permission.automationTarget else { return }
        let status = Self.readAutomation(of: target, asking: false)
        // An app that is not running gives no answer. Keep what is already known then.
        if status == .unknown, statuses[permission] != nil { return }
        set(status, for: permission)
    }

    func refreshFinderAutomation() { refreshAutomation(.finderAutomation) }

    /// Shows the macOS prompt. Waits for the answer off the main thread, so the app keeps going.
    private func askForAutomation(_ permission: AppPermission) async {
        guard let target = permission.automationTarget else { return }
        if NSRunningApplication.runningApplications(withBundleIdentifier: target).isEmpty,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: target) {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        }
        // A refusal from earlier shows up here, once the other app is running.
        let before = Self.readAutomation(of: target, asking: false)
        guard before != .denied else {
            set(before, for: permission)
            openSettings(for: permission)
            return
        }
        let answer = await Task.detached(priority: .userInitiated) {
            Self.readAutomation(of: target, asking: true)
        }.value
        set(answer, for: permission)
    }

    nonisolated private static func readAutomation(of bundleID: String, asking: Bool) -> PermissionStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        let code = AEDeterminePermissionToAutomateTarget(
            target.aeDesc,
            AEEventClass(typeWildCard),
            AEEventID(typeWildCard),
            asking
        )
        return AppPermission.automationStatus(code: Int(code))
    }

    // MARK: - Desktop folder

    /// macOS has no way to look this one up, so Desktop Manager reports how reading went.
    func note(_ status: PermissionStatus, for permission: AppPermission) { set(status, for: permission) }

    // MARK: - Watching System Settings

    private func set(_ status: PermissionStatus, for permission: AppPermission) {
        if statuses[permission] != status { statuses[permission] = status }
    }

    /// Checks one permission every two seconds, for at most five minutes, after the user went to
    /// System Settings for it. A switch turned off there is noticed as well as one turned on.
    private func watch(_ permission: AppPermission) {
        watched = permission
        watchDeadline = Date().addingTimeInterval(300)
        guard watchTimer == nil else { return }
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkWatched() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        watchTimer = timer
    }

    private func checkWatched() {
        guard let watched, let watchDeadline, Date() < watchDeadline else {
            watchTimer?.invalidate()
            watchTimer = nil
            return
        }
        switch watched {
        case .accessibility: refreshAccessibility()
        case .finderAutomation, .systemEvents: refreshAutomation(watched)
        case .desktopFolder: break
        }
    }
}
