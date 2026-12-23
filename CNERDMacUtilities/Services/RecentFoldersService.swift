import AppKit
import ApplicationServices
import Observation
import OSLog

/// Clears Finder's Recent Folders, the list in Go > Recent Folders and in the menu of Finder's
/// icon in the Apple Dock.
///
/// It presses Finder's own Clear Menu command through the Accessibility permission. No menu
/// opens, Finder stays where it is, and nothing is restarted. Finder's preferences are never
/// edited. If the command cannot be found for certain, nothing is pressed.
@MainActor
@Observable
final class RecentFoldersService {
    enum Outcome: Equatable, Sendable {
        case cleared(Int)
        case alreadyEmpty
        case needsPermission
        case finderNotRunning
        /// Finder's menu is not the way this version of the app knows it.
        case commandNotFound
        /// The command was pressed and folders are still listed.
        case notCleared

        /// True when the list is empty now, so the next clearing is a day away.
        var isDone: Bool {
            switch self {
            case .cleared, .alreadyEmpty: true
            default: false
            }
        }
    }

    private(set) var lastOutcome: Outcome?
    private(set) var isClearing = false

    private let settings: AppSettings
    @ObservationIgnored private var timer: Timer?

    init(settings: AppSettings) {
        self.settings = settings
    }

    /// Looks once an hour whether the daily clearing is due. A clearing that did not work, for
    /// example while Finder was not running, is tried again an hour later.
    func start() {
        guard !AppInfo.isRunningTests else { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.clearIfDue() }
        }
        timer.tolerance = 5 * 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            self?.clearIfDue()
        }
    }

    /// The switch. Turning it on clears the list right away, then once a day.
    func setAutomatic(_ isOn: Bool) {
        settings.finderClearsRecentFolders = isOn
        if isOn { Task { await clear() } }
    }

    private func clearIfDue() {
        guard settings.finderEnabled, settings.finderClearsRecentFolders,
              RecentFoldersRules.isClearDue(lastClear: settings.finderRecentFoldersLastClear)
        else { return }
        Task { await clear() }
    }

    func clear() async {
        guard settings.finderEnabled, !isClearing else { return }
        isClearing = true
        // Off the main thread: Finder answers each question about its menus in turn.
        let outcome = await Task.detached(priority: .userInitiated) { await Self.pressClearMenu() }.value
        isClearing = false
        lastOutcome = outcome
        if outcome.isDone { settings.finderRecentFoldersLastClear = Date() }
    }

    // MARK: - Finder's menu

    nonisolated private static let log = Logger(subsystem: "ai.cnerd.MacUtilities", category: "RecentFolders")

    nonisolated private static func pressClearMenu() async -> Outcome {
        guard AXIsProcessTrusted() else { return .needsPermission }
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else { return .finderNotRunning }
        let app = AXUIElementCreateApplication(finder.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 2)

        guard let (line, finding) = findClearLine(in: app) else {
            log.error("Finder's Clear Menu command for Recent Folders was not found. Nothing was pressed.")
            return .commandNotFound
        }
        guard case .canClear(_, let folders) = finding else { return .alreadyEmpty }
        let pressed = AXUIElementPerformAction(line, kAXPressAction as CFString)
        // Finder empties the menu a moment later. Looks again until it has, for two seconds.
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(200))
            if let (_, now) = findClearLine(in: app), now == .empty {
                log.info("Cleared \(folders) recent folders.")
                return .cleared(folders)
            }
        }
        log.error("Clear Menu was pressed (result \(pressed.rawValue)) and folders are still listed.")
        return .notCleared
    }

    /// Looks through the submenus of Finder's menu bar for the one with the Recent Folders command.
    nonisolated private static func findClearLine(in app: AXUIElement) -> (AXUIElement, RecentFoldersRules.Finding)? {
        guard let bar = value(app, kAXMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return nil }
        // swiftlint:disable:next force_cast
        for title in children(bar as! AXUIElement) {
            for item in children(title).flatMap(children) {
                for submenu in children(item) {
                    let elements = children(submenu)
                    let lines = elements.map {
                        RecentFoldersRules.Line(identifier: value($0, kAXIdentifierAttribute) as? String)
                    }
                    let finding = RecentFoldersRules.find(in: lines)
                    if finding == .notThisMenu { continue }
                    guard let index = lines.firstIndex(where: { $0.identifier == RecentFoldersRules.clearCommand }) else { continue }
                    return (elements[index], finding)
                }
            }
        }
        return nil
    }

    nonisolated private static func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    nonisolated private static func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }
}
