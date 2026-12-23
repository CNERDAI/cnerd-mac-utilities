import AppKit
import Observation

/// Check for Updates: asks GitHub for the newest release and installs it after a yes.
///
/// The only network connection the app makes. It asks GitHub's public release list for this
/// project, and downloads the installer when the person chooses to install. Nothing about the
/// person or the Mac is sent. The automatic check asks at most once a day and can be turned off.
@MainActor
@Observable
final class UpdateService {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(AvailableUpdate)
        case installing(AvailableUpdate)
        case failed(String)
    }

    /// Who asked, which decides how the answer is shown.
    enum Trigger {
        /// The button on the General Settings page, which shows the answer on the page.
        case settingsPage
        /// The menu bar icon or the app menu: the answer comes as a message.
        case menu
        /// The daily check: a message only when there is something new.
        case automatic
    }

    private(set) var state: State = .idle

    private let settings: AppSettings
    @ObservationIgnored private var timer: Timer?

    init(settings: AppSettings) {
        self.settings = settings
    }

    var isBusy: Bool {
        switch state {
        case .checking, .installing: true
        default: false
        }
    }

    /// True when this copy can install an update by itself. A copy signed "to run locally" has
    /// no developer team to compare a download with, so it sends the person to GitHub instead.
    var canInstall: Bool { Self.teamID != nil }

    /// Read once: the running copy's signature does not change while it runs.
    private static let teamID = UpdateInstaller.runningTeamID()

    // MARK: - Automatic check

    /// Starts the daily check. The first look is a little after launch, so it never slows the start.
    func start() {
        guard !AppInfo.isRunningTests else { return }
        timer?.invalidate()
        let timer = Timer(timeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            self?.checkIfDue()
        }
    }

    private func checkIfDue() {
        guard settings.updatesCheckAutomatically, !isBusy, UpdateRules.isCheckDue(lastCheck: settings.updatesLastCheck) else { return }
        Task { await check(.automatic) }
    }

    // MARK: - Check

    func check(_ trigger: Trigger) async {
        guard !isBusy else { return }
        state = .checking
        do {
            let release = try await Self.fetchLatestRelease()
            settings.updatesLastCheck = Date()
            let current = AppVersion(AppInfo.version) ?? AppVersion("0.0.0")!
            if let update = UpdateRules.update(from: release, newerThan: current) {
                state = .available(update)
                if trigger != .settingsPage { offer(update) }
            } else {
                state = .upToDate
                if trigger == .menu { tell("You have the newest version.", "\(AppInfo.name) \(AppInfo.version) is the newest version.") }
            }
        } catch {
            let message = (error as? UpdateError)?.message ?? "GitHub could not be reached. Check the internet connection and try again."
            state = .failed(message)
            if trigger == .menu { tell("The update check did not work.", message) }
        }
    }

    nonisolated private static func fetchLatestRelease() async throws -> GitHubRelease {
        var request = URLRequest(url: UpdateRules.latestReleaseURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await UpdateInstaller.session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw UpdateError(message: "GitHub did not answer.") }
        guard http.statusCode == 200 else {
            throw UpdateError(message: http.statusCode == 403 || http.statusCode == 429
                ? "GitHub asked to wait before checking again. Try again in an hour."
                : "GitHub did not answer the update check (error \(http.statusCode)).")
        }
        guard data.count < 2_000_000, let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else {
            throw UpdateError(message: "GitHub's answer could not be read.")
        }
        return release
    }

    // MARK: - Install

    /// Asks whether to install, with the release notes.
    func offer(_ update: AvailableUpdate) {
        FrontModal.afterThisTurn { [weak self] in
            guard let self else { return }
            let alert = NSAlert()
            alert.messageText = "\(AppInfo.name) \(update.version) is available"
            alert.informativeText = "You have version \(AppInfo.version).\n\n" + update.notes
            alert.addButton(withTitle: self.canInstall ? "Install and Relaunch" : "Download")
            alert.addButton(withTitle: "Later")
            alert.addButton(withTitle: "Release Notes")
            switch FrontModal.run(alert) {
            case .alertFirstButtonReturn:
                if self.canInstall {
                    Task { await self.install(update) }
                } else {
                    NSWorkspace.shared.open(update.pageURL)
                }
            case .alertThirdButtonReturn:
                NSWorkspace.shared.open(update.pageURL)
            default:
                break
            }
        }
    }

    /// Downloads, checks, and installs the update, then quits so the new version can start.
    func install(_ update: AvailableUpdate) async {
        guard !isBusy else { return }
        guard let teamID = Self.teamID, let bundleID = Bundle.main.bundleIdentifier else {
            NSWorkspace.shared.open(update.pageURL)
            return
        }
        state = .installing(update)
        let running = Bundle.main.bundleURL
        do {
            // Off the main thread: downloading, checking signatures, and copying take a while.
            let ready = try await Task.detached(priority: .userInitiated) {
                try await UpdateInstaller.prepare(update, teamID: teamID, bundleID: bundleID, runningApp: running)
            }.value
            UpdateInstaller.swapAfterQuit(staged: ready.staged, target: ready.target)
            // Quitting brings the macOS Dock back if this app turned it off, and the new version
            // turns it off again as it starts.
            NSApp.terminate(nil)
        } catch let error as UpdateError {
            state = .failed(error.message)
            tell("The update was not installed.", error.message)
            if let installer = error.installer { NSWorkspace.shared.activateFileViewerSelecting([installer]) }
        } catch {
            state = .failed(error.localizedDescription)
            tell("The update was not installed.", error.localizedDescription)
        }
    }

    private func tell(_ title: String, _ message: String) {
        FrontModal.afterThisTurn {
            let alert = NSAlert()
            alert.messageText = title
            alert.informativeText = message
            FrontModal.run(alert)
        }
    }
}
