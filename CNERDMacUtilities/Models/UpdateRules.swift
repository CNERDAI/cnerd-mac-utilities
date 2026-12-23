import Foundation

/// A version number such as 1.7.0, compared number by number, so 1.10.0 is newer than 1.9.0.
struct AppVersion: Comparable, CustomStringConvertible, Sendable {
    let parts: [Int]

    /// Reads "1.7.0" or the tag "v1.7.0". Nil for anything else.
    init?(_ text: String) {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("v") || value.hasPrefix("V") { value.removeFirst() }
        let pieces = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(pieces.count) else { return nil }
        var numbers: [Int] = []
        for piece in pieces {
            guard !piece.isEmpty, piece.allSatisfy(\.isASCII), piece.allSatisfy(\.isNumber), let number = Int(piece) else { return nil }
            numbers.append(number)
        }
        parts = numbers
    }

    var description: String { parts.map(String.init).joined(separator: ".") }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.parts.count, rhs.parts.count)
        for index in 0..<count {
            let left = index < lhs.parts.count ? lhs.parts[index] : 0
            let right = index < rhs.parts.count ? rhs.parts[index] : 0
            if left != right { return left < right }
        }
        return false
    }

    static func == (lhs: AppVersion, rhs: AppVersion) -> Bool { !(lhs < rhs) && !(rhs < lhs) }
}

/// What GitHub says about a release. Only the fields the update check needs.
struct GitHubRelease: Decodable, Sendable {
    struct Asset: Decodable, Sendable {
        let name: String
        let browserDownloadURL: URL
        let size: Int

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
        }
    }

    let tagName: String
    let htmlURL: URL
    let body: String?
    let draft: Bool
    let prerelease: Bool
    let assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case body
        case draft
        case prerelease
        case assets
    }
}

/// A newer version that can be installed.
struct AvailableUpdate: Equatable, Sendable {
    let version: AppVersion
    /// The release notes, shortened for a message.
    let notes: String
    let pageURL: URL
    let installerURL: URL
    let installerSize: Int
    let checksumURL: URL
}

/// The pure rules of the update check. Kept apart from the network and the disk so they can be tested.
enum UpdateRules {
    /// The GitHub project the updates come from.
    static let owner = "CNERDAI"
    static let repository = "cnerd-mac-utilities"
    static var latestReleaseURL: URL {
        URL(string: "https://api.github.com/repos/\(owner)/\(repository)/releases/latest")!
    }

    /// An installer larger than this is not ours. A release is about 6 MB.
    static let largestInstaller = 300 * 1024 * 1024
    /// How often the automatic check asks GitHub.
    static let checkInterval: TimeInterval = 24 * 60 * 60

    /// The installer's name in a release, as `release.sh` names it.
    static func installerName(for version: AppVersion) -> String {
        "CNERD-Mac-Utilities-\(version).dmg"
    }

    /// The update a release offers, or nil when it is not newer, is a draft or a test release,
    /// or is missing its installer or checksum.
    static func update(from release: GitHubRelease, newerThan current: AppVersion) -> AvailableUpdate? {
        guard !release.draft, !release.prerelease,
              let version = AppVersion(release.tagName), version > current
        else { return nil }
        let name = installerName(for: version)
        guard let installer = release.assets.first(where: { $0.name == name }),
              let checksum = release.assets.first(where: { $0.name == name + ".sha256" }),
              installer.size > 0, installer.size <= largestInstaller,
              isTrustedDownload(installer.browserDownloadURL), isTrustedDownload(checksum.browserDownloadURL),
              isTrustedPage(release.htmlURL)
        else { return nil }
        return AvailableUpdate(
            version: version,
            notes: shortNotes(release.body ?? ""),
            pageURL: release.htmlURL,
            installerURL: installer.browserDownloadURL,
            installerSize: installer.size,
            checksumURL: checksum.browserDownloadURL
        )
    }

    /// Downloads only come from this project's releases on GitHub, over HTTPS.
    static func isTrustedDownload(_ url: URL) -> Bool {
        url.scheme == "https" && url.host() == "github.com"
            && url.path(percentEncoded: false).hasPrefix("/\(owner)/\(repository)/releases/download/")
    }

    static func isTrustedPage(_ url: URL) -> Bool {
        url.scheme == "https" && url.host() == "github.com"
            && url.path(percentEncoded: false).hasPrefix("/\(owner)/\(repository)/")
    }

    /// The SHA-256 in a ".sha256" file, as `shasum -a 256` writes it, in lower case.
    static func checksum(fromFile text: String) -> String? {
        guard let first = text.split(whereSeparator: \.isWhitespace).first else { return nil }
        let value = first.lowercased()
        guard value.count == 64, value.allSatisfy({ $0.isHexDigit }) else { return nil }
        return value
    }

    /// The release notes for the message: plain text, no longer than `limit` letters.
    static func shortNotes(_ body: String, limit: Int = 900) -> String {
        let lines = body
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                var text = String(line).trimmingCharacters(in: .whitespaces)
                while text.hasPrefix("#") { text.removeFirst() }
                text = text.replacingOccurrences(of: "**", with: "")
                text = text.replacingOccurrences(of: "`", with: "")
                if text.hasPrefix("- ") || text.hasPrefix("* ") { text = "• " + text.dropFirst(2) }
                return text.trimmingCharacters(in: .whitespaces)
            }
        var result = lines.joined(separator: "\n")
        while result.contains("\n\n\n") { result = result.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        guard result.count > limit else { return result }
        return String(result.prefix(limit)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    /// Where the update goes. Normally where this copy of the app is. A copy that runs from a
    /// build folder, a disk image, or a place macOS moved it to for safety installs to the
    /// Applications folder instead. The path never ends in a slash, also when the app is there:
    /// the swap script adds an ending to it.
    static func installLocation(for running: URL, appName: String) -> URL {
        let path = running.standardizedFileURL.path(percentEncoded: false)
        let temporary = path.contains("/Build/Products/") || path.hasPrefix("/Volumes/")
            || path.contains("/AppTranslocation/") || path.hasPrefix("/private/var/folders/")
        guard temporary else { return URL(fileURLWithPath: PathText.path(running), isDirectory: false) }
        return URL(fileURLWithPath: "/Applications/\(appName).app", isDirectory: false)
    }

    /// The code signing requirement a downloaded copy must meet: signed by Apple's Developer ID
    /// program, by the same developer team as the copy that is running, with this app's identifier.
    static func codeRequirement(teamID: String, bundleID: String) -> String? {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "."))
        guard !teamID.isEmpty, teamID.unicodeScalars.allSatisfy(CharacterSet.alphanumerics.contains),
              !bundleID.isEmpty, bundleID.unicodeScalars.allSatisfy(allowed.contains)
        else { return nil }
        return "anchor apple generic"
            + " and certificate 1[field.1.2.840.113635.100.6.2.6]"
            + " and certificate leaf[field.1.2.840.113635.100.6.1.13]"
            + " and certificate leaf[subject.OU] = \"\(teamID)\""
            + " and identifier \"\(bundleID)\""
    }

    /// True when the automatic check is due.
    static func isCheckDue(lastCheck: Date?, now: Date = Date()) -> Bool {
        guard let lastCheck else { return true }
        return now.timeIntervalSince(lastCheck) >= checkInterval || lastCheck > now
    }
}
