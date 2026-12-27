import Foundation

/// What is known about one macOS permission of this app.
enum PermissionStatus: Equatable, Sendable {
    case granted
    /// macOS 27.3 and later: allowed for some apps only, not for all of them.
    case someApps
    case denied
    case notRequested
    /// macOS gives no answer right now, for example while the other app is not running.
    case unknown

    var title: String {
        switch self {
        case .granted: "Allowed"
        case .someApps: "Some apps only"
        case .denied: "Not allowed"
        case .notRequested: "Not requested yet"
        case .unknown: "Not checked yet"
        }
    }
}

/// The macOS permissions this app can use. Only macOS can switch one on or off. The app can
/// ask, open the right list in System Settings, and explain what to do there.
enum AppPermission: String, CaseIterable, Identifiable, Sendable {
    case accessibility
    case finderAutomation
    case systemEvents
    case desktopFolder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accessibility: "Accessibility"
        case .finderAutomation: "Automation: Finder"
        case .systemEvents: "Automation: System Events"
        case .desktopFolder: "Desktop Folder"
        }
    }

    var purpose: String {
        switch self {
        case .accessibility: "Lets this app move and resize the windows of other apps, read the Dock's badges, and clear Finder's Recent Folders."
        case .finderAutomation: "Lets this app ask Finder which files are selected, and empty the Trash when you choose that."
        case .systemEvents: "Lets the Dock switches change the Dock's auto-hide, position, and size."
        case .desktopFolder: "Lets Desktop Manager list the files on your Desktop."
        }
    }

    /// What to do in System Settings, in order.
    var steps: [String] {
        let app = AppInfo.name
        return switch self {
        case .accessibility: [
            "In the Accessibility list, turn on \(app).",
            "Already on? Turn it off, then on again. macOS can hold on to an approval for an older copy of the app.",
            "Not in the list? Click the add button (+) and choose \(app) in Applications."
        ]
        case .finderAutomation: ["In the Automation list, open \(app).", "Turn on Finder."]
        case .systemEvents: ["In the Automation list, open \(app).", "Turn on System Events."]
        case .desktopFolder: ["In the Files & Folders list, open \(app).", "Turn on Desktop Folder."]
        }
    }

    var settingsPane: SystemSettingsPane {
        switch self {
        case .accessibility: .accessibility
        case .finderAutomation, .systemEvents: .automation
        case .desktopFolder: .filesAndFolders
        }
    }

    /// The app that Apple Events go to, for the two Automation permissions.
    var automationTarget: String? {
        switch self {
        case .finderAutomation: "com.apple.finder"
        case .systemEvents: "com.apple.systemevents"
        case .accessibility, .desktopFolder: nil
        }
    }

    /// Reads the answer of `AEDeterminePermissionToAutomateTarget`.
    static func automationStatus(code: Int) -> PermissionStatus {
        switch code {
        case 0: .granted
        case -1743: .denied          // errAEEventNotPermitted
        case -1744: .notRequested    // errAEEventWouldRequireUserConsent
        default: .unknown            // for example -600, the app is not running
        }
    }

    /// `trusted` is true when at least one app may be controlled, `forAllApps` when all may be.
    static func accessibilityStatus(trusted: Bool, forAllApps: Bool) -> PermissionStatus {
        if forAllApps { return .granted }
        return trusted ? .someApps : .denied
    }
}
