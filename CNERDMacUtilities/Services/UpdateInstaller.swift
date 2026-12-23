import CryptoKit
import Darwin
import Foundation
import Security

/// Why an update could not be installed, in words for the person.
struct UpdateError: Error, Equatable {
    let message: String
    /// The downloaded installer, kept when it passed every check but could not be put in place,
    /// so the person can open it and drag the app over by hand.
    var installer: URL?
}

/// Downloads a release, proves it is genuine, and puts it in place once this app has quit.
///
/// Checks, in this order, and nothing is changed until every one passes:
/// 1. The installer comes from this project's releases on GitHub, over HTTPS (`UpdateRules`).
/// 2. Its SHA-256 matches the `.sha256` file of the same release.
/// 3. The app inside it is signed with a Developer ID by the same team as this copy, has this
///    app's identifier, and passes a strict signature check of every part (`codeRequirement`).
/// 4. Gatekeeper accepts it as notarized by Apple.
/// 5. Its version is the one the release says.
/// Then the new copy waits beside the old one, and a tiny script swaps them after this app quits
/// and opens the new one. If the swap fails, the old copy is put back.
enum UpdateInstaller {
    static let appName = AppInfo.name

    /// The team that signed the running copy, or nil for a copy signed "to run locally".
    nonisolated static func runningTeamID() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess, let staticCode else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dictionary = info as? [String: Any]
        else { return nil }
        return dictionary[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// Downloads and checks the update, and puts the new copy beside the old one.
    /// Returns the waiting copy and the place it goes.
    nonisolated static func prepare(_ update: AvailableUpdate, teamID: String, bundleID: String, runningApp: URL) async throws -> (staged: URL, target: URL) {
        guard let requirement = UpdateRules.codeRequirement(teamID: teamID, bundleID: bundleID) else {
            throw UpdateError(message: "This copy of the app cannot check the signature of an update.")
        }
        let target = UpdateRules.installLocation(for: runningApp, appName: appName)
        let folder = target.deletingLastPathComponent()
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("ai.cnerd.MacUtilities-update-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        var keepWork = false
        defer { if !keepWork { try? FileManager.default.removeItem(at: work) } }

        // 1 and 2: download and compare the checksum.
        let installer = work.appendingPathComponent(UpdateRules.installerName(for: update.version))
        try await download(update.installerURL, to: installer, expectedSize: update.installerSize)
        let checksumText = try await smallDownload(update.checksumURL)
        guard let expected = UpdateRules.checksum(fromFile: checksumText) else {
            throw UpdateError(message: "The release's checksum file could not be read.")
        }
        guard try sha256(of: installer) == expected else {
            throw UpdateError(message: "The download does not match the release's checksum. Nothing was changed.")
        }

        // Copy the app out of the installer, next to where it goes, so the swap is one rename.
        let mountPoint = work.appendingPathComponent("mount", isDirectory: true)
        try FileManager.default.createDirectory(at: mountPoint, withIntermediateDirectories: true)
        let attach = run("/usr/bin/hdiutil", ["attach", "-readonly", "-nobrowse", "-noautoopen", "-mountpoint", mountPoint.path(percentEncoded: false), installer.path(percentEncoded: false)])
        guard attach.status == 0, let device = attach.output.firstMatch(of: /\/dev\/disk[0-9]+/).map({ String($0.output) }) else {
            throw UpdateError(message: "The installer could not be opened.")
        }
        defer { _ = run("/usr/bin/hdiutil", ["detach", "-force", device]) }
        let source = mountPoint.appendingPathComponent("\(appName).app", isDirectory: true)
        guard FileManager.default.fileExists(atPath: source.path(percentEncoded: false)) else {
            throw UpdateError(message: "The installer does not hold \(appName).")
        }
        guard FileManager.default.isWritableFile(atPath: folder.path(percentEncoded: false)) else {
            keepWork = true
            throw UpdateError(message: "This app cannot write to \(folder.path(percentEncoded: false)). The update was downloaded and checked. Open it and drag the app to that folder.", installer: installer)
        }
        let staged = folder.appendingPathComponent(".\(appName) update \(update.version).app", isDirectory: true)
        try? FileManager.default.removeItem(at: staged)
        guard run("/usr/bin/ditto", [source.path(percentEncoded: false), staged.path(percentEncoded: false)]).status == 0 else {
            try? FileManager.default.removeItem(at: staged)
            throw UpdateError(message: "The new version could not be copied to \(folder.path(percentEncoded: false)).")
        }

        // 3, 4, and 5, on the copy that will run.
        do {
            try checkSignature(of: staged, requirement: requirement)
            try checkGatekeeper(staged)
            try checkVersion(of: staged, is: update.version, bundleID: bundleID)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
        return (staged, target)
    }

    /// Starts the script that swaps the copies once this app has quit, then opens the new one.
    /// The caller quits the app right after.
    nonisolated static func swapAfterQuit(staged: URL, target: URL) {
        let script = """
        pid="$1"; new="$2"; target="$3"; old="$3.cnerd-old"
        n=0
        while /bin/kill -0 "$pid" 2>/dev/null; do
          /bin/sleep 0.5; n=$((n + 1))
          if [ "$n" -gt 240 ]; then /bin/rm -rf "$new"; exit 1; fi
        done
        /bin/rm -rf "$old"
        if [ -e "$target" ]; then /bin/mv "$target" "$old" || { /bin/rm -rf "$new"; /usr/bin/open "$target"; exit 1; }; fi
        if /bin/mv "$new" "$target"; then
          /bin/rm -rf "$old"
        else
          [ -e "$old" ] && /bin/mv "$old" "$target"
        fi
        /usr/bin/open "$target"
        """
        spawnDetached(["/bin/sh", "-c", script, "cnerd-update", String(getpid()), PathText.path(staged), PathText.path(target)])
    }

    // MARK: - Checks

    nonisolated static func checkSignature(of app: URL, requirement text: String) throws {
        var staticCode: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(app as CFURL, SecCSFlags(), &staticCode) == errSecSuccess, let staticCode,
              SecRequirementCreateWithString(text as CFString, SecCSFlags(), &requirement) == errSecSuccess, let requirement
        else { throw UpdateError(message: "The new version's signature could not be read. Nothing was changed.") }
        let flags = SecCSFlags(rawValue: UInt32(kSecCSCheckAllArchitectures) | UInt32(kSecCSStrictValidate) | UInt32(kSecCSCheckNestedCode))
        guard SecStaticCodeCheckValidity(staticCode, flags, requirement) == errSecSuccess else {
            throw UpdateError(message: "The new version is not signed by CNERD AI's developer certificate, or it was changed after signing. Nothing was changed.")
        }
    }

    nonisolated static func checkGatekeeper(_ app: URL) throws {
        let result = run("/usr/sbin/spctl", ["--assess", "--type", "execute", "-vv", app.path(percentEncoded: false)])
        guard result.status == 0, result.output.contains("Notarized Developer ID") else {
            throw UpdateError(message: "macOS did not accept the new version as notarized by Apple. Nothing was changed.")
        }
    }

    nonisolated static func checkVersion(of app: URL, is version: AppVersion, bundleID: String) throws {
        let info = app.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: info),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              plist["CFBundleIdentifier"] as? String == bundleID,
              let text = plist["CFBundleShortVersionString"] as? String, AppVersion(text) == version
        else { throw UpdateError(message: "The new version is not the one the release names. Nothing was changed.") }
    }

    // MARK: - Pieces

    nonisolated static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private nonisolated static func download(_ url: URL, to destination: URL, expectedSize: Int) async throws {
        let (file, response) = try await session.download(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw UpdateError(message: "GitHub did not send the update. Try again later.")
        }
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? -1
        guard size == expectedSize else {
            try? FileManager.default.removeItem(at: file)
            throw UpdateError(message: "The download is not the size the release says. Nothing was changed.")
        }
        try FileManager.default.moveItem(at: file, to: destination)
    }

    private nonisolated static func smallDownload(_ url: URL) async throws -> String {
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 4096, let text = String(data: data, encoding: .utf8) else {
            throw UpdateError(message: "The release's checksum file could not be downloaded.")
        }
        return text
    }

    /// No cookies, no cache, nothing stored.
    nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 600
        configuration.httpAdditionalHeaders = ["User-Agent": "CNERD-Mac-Utilities/\(AppInfo.version)"]
        return URLSession(configuration: configuration)
    }()

    nonisolated static func run(_ tool: String, _ arguments: [String]) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return (-1, "")
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
    }

    /// Runs a command in its own session, so it keeps going after this app quits. See `DockGuard`.
    private nonisolated static func spawnDetached(_ args: [String]) {
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT))
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        for fd in [STDIN_FILENO, STDOUT_FILENO, STDERR_FILENO] {
            posix_spawn_file_actions_addopen(&actions, fd, "/dev/null", fd == STDIN_FILENO ? O_RDONLY : O_WRONLY, 0)
        }
        let cArgs = args.map { strdup($0) } + [nil]
        defer { cArgs.forEach { free($0) } }
        var pid: pid_t = 0
        posix_spawn(&pid, args[0], &actions, &attributes, cArgs, environ)
    }
}
