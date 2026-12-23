import Security
import XCTest
@testable import CNERDMacUtilities

/// Copy Path in Finder's right-click menu.
final class PathTextTests: XCTestCase {
    func testCopyPathGivesTheFolderAnItemIsIn() {
        let file = URL(fileURLWithPath: "/Users/pat/Documents/Quotes/Smith Job.pdf")
        XCTAssertEqual(PathText.folders(of: [file]), "/Users/pat/Documents/Quotes")
        XCTAssertEqual(PathText.fullPaths(of: [file]), "/Users/pat/Documents/Quotes/Smith Job.pdf")
    }

    func testAFolderHasNoSlashAtTheEnd() {
        let folder = URL(fileURLWithPath: "/Users/pat/Documents/Quotes/", isDirectory: true)
        XCTAssertEqual(PathText.fullPaths(of: [folder]), "/Users/pat/Documents/Quotes")
        XCTAssertEqual(PathText.folders(of: [folder]), "/Users/pat/Documents")
    }

    func testSeveralItemsGiveOneLineEachAndEachFolderOnce() {
        let items = [
            URL(fileURLWithPath: "/Users/pat/a.txt"),
            URL(fileURLWithPath: "/Users/pat/b.txt"),
            URL(fileURLWithPath: "/Volumes/Backup/c.txt"),
        ]
        XCTAssertEqual(PathText.folders(of: items), "/Users/pat\n/Volumes/Backup")
        XCTAssertEqual(PathText.fullPaths(of: items), "/Users/pat/a.txt\n/Users/pat/b.txt\n/Volumes/Backup/c.txt")
    }

    func testTheTopOfTheDiskAndSpacesAndAccents() {
        XCTAssertEqual(PathText.folders(of: [URL(fileURLWithPath: "/")]), "/")
        XCTAssertEqual(PathText.folders(of: [URL(fileURLWithPath: "/Applications")]), "/")
        let odd = URL(fileURLWithPath: "/Users/pat/Café Menu (Final) #2.docx")
        XCTAssertEqual(PathText.fullPaths(of: [odd]), "/Users/pat/Café Menu (Final) #2.docx", "No escaping and no percent signs")
        XCTAssertEqual(PathText.folders(of: []), "")
    }
}

/// The search window's ranking.
final class SearchRankingTests: XCTestCase {
    private func app(_ name: String) -> SearchItem {
        SearchItem(url: URL(fileURLWithPath: "/Applications/\(name).app"), name: name, kind: .app)
    }

    func testTheBestFitComesFirst() {
        let apps = ["Safari", "Messages", "Visual Studio Code", "Xcode", "Calculator", "Calendar", "TextEdit"].map(app)
        XCTAssertEqual(SearchRanking.rank(apps, query: "safari", limit: 8).map(\.name), ["Safari"])
        XCTAssertEqual(SearchRanking.rank(apps, query: "cal", limit: 8).map(\.name), ["Calendar", "Calculator"], "Shorter name first when both start the same")
        XCTAssertEqual(SearchRanking.rank(apps, query: "code", limit: 8).map(\.name), ["Visual Studio Code", "Xcode"], "The start of a word beats the middle of one")
        XCTAssertEqual(SearchRanking.rank(apps, query: "vsc", limit: 8).first?.name, "Visual Studio Code")
        XCTAssertEqual(SearchRanking.rank(apps, query: "stu cod", limit: 8).first?.name, "Visual Studio Code")
        XCTAssertEqual(SearchRanking.rank(apps, query: "edit", limit: 8).first?.name, "TextEdit", "A capital inside a name starts a word")
    }

    func testCaseAccentsAndNothing() {
        XCTAssertEqual(SearchRanking.score("Café Menu", query: "CAFE"), 1)
        XCTAssertNil(SearchRanking.score("Safari", query: "zz"))
        XCTAssertNil(SearchRanking.score("Safari", query: "   "))
        XCTAssertTrue(SearchRanking.rank([app("Safari")], query: "", limit: 8).isEmpty)
    }

    func testTheLimitIsKept() {
        let apps = (1...20).map { app("App \($0)") }
        XCTAssertEqual(SearchRanking.rank(apps, query: "app", limit: 8).count, 8)
    }

    func testTheAppListFindsRealApps() {
        let catalog = SearchRanking.appCatalog()
        XCTAssertTrue(catalog.contains { $0.name == "Finder" })
        XCTAssertTrue(catalog.contains { $0.id == "/System/Applications/Calculator.app" })
        XCTAssertEqual(Set(catalog.map(\.id)).count, catalog.count, "Each app once")
    }

    func testTypedWildcardsAreSearchedForAsThemselves() {
        XCTAssertEqual(SearchController.escapedForLike("a*b?c"), "a\\*b\\?c")
    }

    @MainActor
    func testArrowKeysStayInsideTheList() {
        let search = SearchController()
        search.moveSelection(1)
        XCTAssertEqual(search.selection, 0, "No lines, nothing to move to")
    }
}

/// Check for Updates.
final class UpdateRulesTests: XCTestCase {
    private func release(tag: String = "v1.7.0", draft: Bool = false, prerelease: Bool = false, assets: [String]? = nil, host: String = "github.com") throws -> GitHubRelease {
        let names = assets ?? ["CNERD-Mac-Utilities-1.7.0.dmg", "CNERD-Mac-Utilities-1.7.0.dmg.sha256"]
        let list = names.map { name in
            """
            {"name": "\(name)", "size": 6400000, "browser_download_url": "https://\(host)/CNERDAI/cnerd-mac-utilities/releases/download/\(tag)/\(name)"}
            """
        }.joined(separator: ",")
        let json = """
        {"tag_name": "\(tag)", "html_url": "https://github.com/CNERDAI/cnerd-mac-utilities/releases/tag/\(tag)",
         "body": "## New\\n- **Copy Path** in Finder", "draft": \(draft), "prerelease": \(prerelease), "assets": [\(list)]}
        """
        return try JSONDecoder().decode(GitHubRelease.self, from: Data(json.utf8))
    }

    private let current = AppVersion("1.6.2")!

    func testVersionsCompareNumberByNumber() {
        XCTAssertLessThan(AppVersion("1.9.0")!, AppVersion("1.10.0")!)
        XCTAssertLessThan(AppVersion("1.6.2")!, AppVersion("v1.7.0")!)
        XCTAssertEqual(AppVersion("1.7")!, AppVersion("1.7.0")!)
        XCTAssertNil(AppVersion("1.7.0-beta"))
        XCTAssertNil(AppVersion(""))
        XCTAssertNil(AppVersion("1..0"))
    }

    func testANewerReleaseIsOffered() throws {
        let update = try XCTUnwrap(UpdateRules.update(from: release(), newerThan: current))
        XCTAssertEqual(update.version.description, "1.7.0")
        XCTAssertEqual(update.installerURL.lastPathComponent, "CNERD-Mac-Utilities-1.7.0.dmg")
        XCTAssertEqual(update.checksumURL.lastPathComponent, "CNERD-Mac-Utilities-1.7.0.dmg.sha256")
        XCTAssertEqual(update.notes, "New\n• Copy Path in Finder")
    }

    func testOnlyAGenuineNewerFinishedReleaseIsOffered() throws {
        XCTAssertNil(UpdateRules.update(from: try release(tag: "v1.6.2"), newerThan: current), "Same version")
        XCTAssertNil(UpdateRules.update(from: try release(tag: "v1.5.0"), newerThan: current), "Older")
        XCTAssertNil(UpdateRules.update(from: try release(draft: true), newerThan: current))
        XCTAssertNil(UpdateRules.update(from: try release(prerelease: true), newerThan: current))
        XCTAssertNil(UpdateRules.update(from: try release(assets: ["CNERD-Mac-Utilities-1.7.0.dmg"]), newerThan: current), "No checksum")
        XCTAssertNil(UpdateRules.update(from: try release(assets: ["Other.dmg", "Other.dmg.sha256"]), newerThan: current), "Not our installer")
        XCTAssertNil(UpdateRules.update(from: try release(host: "example.com"), newerThan: current), "Not from GitHub")
    }

    func testDownloadsComeOnlyFromThisProjectOverHTTPS() {
        XCTAssertTrue(UpdateRules.isTrustedDownload(URL(string: "https://github.com/CNERDAI/cnerd-mac-utilities/releases/download/v1.7.0/x.dmg")!))
        XCTAssertFalse(UpdateRules.isTrustedDownload(URL(string: "http://github.com/CNERDAI/cnerd-mac-utilities/releases/download/v1.7.0/x.dmg")!))
        XCTAssertFalse(UpdateRules.isTrustedDownload(URL(string: "https://github.com/someone/cnerd-mac-utilities/releases/download/v1.7.0/x.dmg")!))
        XCTAssertFalse(UpdateRules.isTrustedDownload(URL(string: "https://github.com.evil.example/CNERDAI/cnerd-mac-utilities/releases/download/v1.7.0/x.dmg")!))
    }

    func testTheChecksumFile() {
        let hash = String(repeating: "a1", count: 32)
        XCTAssertEqual(UpdateRules.checksum(fromFile: "\(hash.uppercased())  release/CNERD-Mac-Utilities-1.7.0.dmg\n"), hash)
        XCTAssertNil(UpdateRules.checksum(fromFile: "not a checksum"))
        XCTAssertNil(UpdateRules.checksum(fromFile: ""))
    }

    func testTheChecksumOfAFile() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("cnerd-sha-\(UUID().uuidString)")
        try Data("abc".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        XCTAssertEqual(try UpdateInstaller.sha256(of: file), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    func testWhereAnUpdateGoes() {
        let installed = URL(fileURLWithPath: "/Applications/CNERD Mac Utilities.app")
        XCTAssertEqual(UpdateRules.installLocation(for: installed, appName: "CNERD Mac Utilities").path(percentEncoded: false), "/Applications/CNERD Mac Utilities.app")
        let mine = URL(fileURLWithPath: "/Users/pat/Apps/CNERD Mac Utilities.app")
        XCTAssertEqual(UpdateRules.installLocation(for: mine, appName: "CNERD Mac Utilities").path(percentEncoded: false), "/Users/pat/Apps/CNERD Mac Utilities.app")
        for temporary in [
            "/Users/pat/Dev/x/build/Build/Products/Debug/CNERD Mac Utilities.app",
            "/Volumes/CNERD Mac Utilities/CNERD Mac Utilities.app",
            "/private/var/folders/xy/AppTranslocation/ABC/d/CNERD Mac Utilities.app",
        ] {
            XCTAssertEqual(UpdateRules.installLocation(for: URL(fileURLWithPath: temporary), appName: "CNERD Mac Utilities").path(percentEncoded: false),
                           "/Applications/CNERD Mac Utilities.app", temporary)
        }
    }

    /// A path to a folder that exists must not gain a slash: the swap script would then try to
    /// move the app into itself, and no update could be installed.
    func testAnUpdateGoesToAPathWithNoSlashWhenTheAppIsThere() {
        let there = URL(fileURLWithPath: "/System/Applications/TextEdit.app", isDirectory: true)
        XCTAssertEqual(UpdateRules.installLocation(for: there, appName: "TextEdit").path(percentEncoded: false), "/System/Applications/TextEdit.app")
    }

    func testTheSignatureRequirementIsValidAndRefusesOtherApps() async throws {
        let text = try XCTUnwrap(UpdateRules.codeRequirement(teamID: "6T5YW8BTR2", bundleID: "ai.cnerd.MacUtilities"))
        var requirement: SecRequirement?
        XCTAssertEqual(SecRequirementCreateWithString(text as CFString, SecCSFlags(), &requirement), errSecSuccess)
        XCTAssertNil(UpdateRules.codeRequirement(teamID: "X\" or anchor apple", bundleID: "ai.cnerd.MacUtilities"), "Nothing can be slipped into the requirement")
        XCTAssertNil(UpdateRules.codeRequirement(teamID: "", bundleID: "ai.cnerd.MacUtilities"))
        // An app signed by Apple, not by CNERD AI's team, is refused.
        let refused = await Task.detached {
            (try? UpdateInstaller.checkSignature(of: URL(fileURLWithPath: "/System/Applications/Calculator.app"), requirement: text)) == nil
        }.value
        XCTAssertTrue(refused)
    }

    func testTheDailyCheck() {
        let now = Date()
        XCTAssertTrue(UpdateRules.isCheckDue(lastCheck: nil, now: now))
        XCTAssertFalse(UpdateRules.isCheckDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        XCTAssertTrue(UpdateRules.isCheckDue(lastCheck: now.addingTimeInterval(-25 * 3600), now: now))
        XCTAssertTrue(UpdateRules.isCheckDue(lastCheck: now.addingTimeInterval(3600), now: now), "A clock that went back")
    }

    func testReleaseNotesAreShortened() {
        let long = String(repeating: "word ", count: 400)
        let notes = UpdateRules.shortNotes(long, limit: 100)
        XCTAssertLessThanOrEqual(notes.count, 101)
        XCTAssertTrue(notes.hasSuffix("…"))
    }
}

/// Quick folders only ever open as folders.
@MainActor
final class QuickFolderSafetyTests: XCTestCase {
    func testAnAppAScriptOrAFileIsNeverOpenedAsAQuickFolder() throws {
        // isPlainFolder is the gate in front of opening. Checked directly, so no Finder window opens.
        XCTAssertFalse(FinderController.isPlainFolder(URL(fileURLWithPath: "/System/Applications/Calculator.app")), "An app")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cnerd-qf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = folder.appendingPathComponent("Projects.command")
        try Data("#!/bin/sh\n".utf8).write(to: script)
        let link = folder.appendingPathComponent("Looks Like A Folder")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: script)
        XCTAssertFalse(FinderController.isPlainFolder(script), "A script")
        XCTAssertFalse(FinderController.isPlainFolder(link), "A link to a script")
        XCTAssertFalse(FinderController.isPlainFolder(folder.appendingPathComponent("Missing")), "Nothing there")
        XCTAssertTrue(FinderController.isPlainFolder(folder), "A real folder")
        XCTAssertFalse(FinderController.showFolderInFinder(script))
    }

    func testTheUpdateSettingTravelsInASettingsFile() {
        let suite = "ai.cnerd.MacUtilities.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertTrue(settings.updatesCheckAutomatically, "On unless turned off")
        settings.updatesCheckAutomatically = false
        XCTAssertEqual(settings.snapshot().updatesCheckAutomatically, false)
        var file = SettingsSnapshot()
        file.updatesCheckAutomatically = true
        settings.apply(file)
        XCTAssertTrue(settings.updatesCheckAutomatically)
    }
}

/// Clearing Finder's Recent Folders: which menu line is pressed, and when.
@MainActor
final class RecentFoldersTests: XCTestCase {
    private typealias Line = RecentFoldersRules.Line
    private let folder = Line(identifier: "cmdRecentFoldersItem:")
    private let divider = Line(identifier: nil)
    private let clear = Line(identifier: "cmdClearRecentFolders:")

    func testTheClearLineOfRecentFoldersIsFound() {
        XCTAssertEqual(RecentFoldersRules.find(in: [folder, folder, divider, clear]), .canClear(index: 3, folders: 2))
    }

    func testAnEmptyListIsNotPressed() {
        XCTAssertEqual(RecentFoldersRules.find(in: [clear]), .empty)
        XCTAssertEqual(RecentFoldersRules.find(in: [divider, clear]), .empty)
    }

    func testNoOtherMenuIsEverPressed() {
        XCTAssertEqual(RecentFoldersRules.find(in: []), .notThisMenu)
        XCTAssertEqual(RecentFoldersRules.find(in: [folder, divider]), .notThisMenu, "No clear line")
        for other in ["clearRecentDocuments:", "clearRecentServers:", "cmdClearRecentFolders", "Clear Menu", ""] {
            XCTAssertEqual(RecentFoldersRules.find(in: [folder, divider, Line(identifier: other)]), .notThisMenu, other)
        }
        XCTAssertEqual(RecentFoldersRules.find(in: [folder, clear, clear]), .notThisMenu, "Not certain which one")
    }

    func testTheDailyClearing() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(RecentFoldersRules.isClearDue(lastClear: nil, now: now))
        XCTAssertFalse(RecentFoldersRules.isClearDue(lastClear: now.addingTimeInterval(-23 * 3600), now: now))
        XCTAssertTrue(RecentFoldersRules.isClearDue(lastClear: now.addingTimeInterval(-24 * 3600), now: now))
        XCTAssertTrue(RecentFoldersRules.isClearDue(lastClear: now.addingTimeInterval(3600), now: now), "The clock was set back")
    }

    func testOnlyAnEmptyListCountsAsDone() {
        XCTAssertTrue(RecentFoldersService.Outcome.cleared(3).isDone)
        XCTAssertTrue(RecentFoldersService.Outcome.alreadyEmpty.isDone)
        for outcome in [RecentFoldersService.Outcome.needsPermission, .finderNotRunning, .commandNotFound, .notCleared] {
            XCTAssertFalse(outcome.isDone)
        }
    }

    func testTheSwitchIsOffAtFirstAndTravelsInASettingsFile() {
        let suite = "ai.cnerd.MacUtilities.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.finderClearsRecentFolders)
        XCTAssertEqual(settings.snapshot().finderClearsRecentFolders, false)
        var file = SettingsSnapshot()
        file.finderClearsRecentFolders = true
        settings.apply(file)
        XCTAssertTrue(settings.finderClearsRecentFolders)
        XCTAssertTrue(AppSettings(defaults: defaults).finderClearsRecentFolders, "Kept after a restart")
    }
}
