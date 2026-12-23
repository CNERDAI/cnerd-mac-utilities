import Foundation
import UniformTypeIdentifiers

/// One thing the search window can open: an app, a file, or a folder.
struct SearchItem: Identifiable, Hashable, Sendable {
    enum Kind: Sendable {
        case app
        case file
        case folder
    }

    let url: URL
    let name: String
    let kind: Kind
    /// The file's type, from Spotlight, so its picture can be drawn without opening the file.
    var contentType: String?

    var id: String { PathText.path(url) }

    /// The folder it is in, with "~" for the home folder. Shown under the name.
    var location: String {
        let folder = PathText.parentPath(of: url)
        let home = NSHomeDirectory()
        var text = folder.hasPrefix(home) ? "~" + folder.dropFirst(home.count) : folder
        while text.count > 1, text.hasSuffix("/") { text.removeLast() }
        return text
    }
}

/// How the search window finds and orders what was typed.
enum SearchRanking {
    /// Lower is better. Nil means the name does not fit what was typed.
    ///
    /// 0 the whole name, 1 the start of the name, 2 the start of a word ("code" finds
    /// Visual Studio Code), 3 the first letters of the words ("vsc"), or the start of a word for
    /// each word typed ("stu cod"), 4 anywhere in the name.
    static func score(_ name: String, query: String) -> Int? {
        let typed = fold(query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return nil }
        let folded = fold(name)
        if folded == typed { return 0 }
        if folded.hasPrefix(typed) { return 1 }
        let nameWords = words(of: name)
        if nameWords.contains(where: { $0.hasPrefix(typed) }) { return 2 }
        let joined = typed.replacingOccurrences(of: " ", with: "")
        if joined.count >= 2, String(nameWords.compactMap(\.first)).hasPrefix(joined) { return 3 }
        let typedWords = typed.split(separator: " ").map(String.init)
        if typedWords.count > 1, typedWords.allSatisfy({ part in nameWords.contains { $0.hasPrefix(part) } }) { return 3 }
        if folded.contains(typed) { return 4 }
        return nil
    }

    /// The items that fit, best first. Equal scores put shorter names first, then A to Z.
    static func rank(_ items: [SearchItem], query: String, limit: Int) -> [SearchItem] {
        let scored = items.compactMap { item in score(item.name, query: query).map { (item, $0) } }
        let sorted = scored.enumerated().sorted { left, right in
            let (a, sa) = left.element
            let (b, sb) = right.element
            if sa != sb { return sa < sb }
            if a.name.count != b.name.count { return a.name.count < b.name.count }
            let order = a.name.localizedStandardCompare(b.name)
            if order != .orderedSame { return order == .orderedAscending }
            return left.offset < right.offset
        }
        return Array(sorted.prefix(limit).map(\.element.0))
    }

    /// The words of a name, lower case. Breaks at spaces, signs, and a capital inside a word,
    /// so "TextEdit" is "text" and "edit".
    static func words(of name: String) -> [String] {
        var result: [String] = []
        var current = ""
        var previous: Character?
        for character in name {
            if !(character.isLetter || character.isNumber) {
                if !current.isEmpty { result.append(current) }
                current = ""
            } else if character.isUppercase, let previous, previous.isLowercase {
                if !current.isEmpty { result.append(current) }
                current = String(character)
            } else {
                current.append(character)
            }
            previous = character
        }
        if !current.isEmpty { result.append(current) }
        return result.map(fold)
    }

    /// Lower case, with accents ignored, so "cafe" finds "Café".
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }

    // MARK: - Apps

    /// The folders apps are kept in. A folder inside one of them, such as Utilities or a
    /// vendor's folder, is looked in too.
    static var appFolders: [URL] {
        [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true),
        ]
    }

    /// Every app in the app folders, each once. Finder is added, since it lives elsewhere.
    /// Only folder listings are read. No app is opened or looked inside.
    nonisolated static func appCatalog(folders: [URL] = appFolders) -> [SearchItem] {
        let files = FileManager.default
        var seen = Set<String>()
        var items: [SearchItem] = []
        func add(_ url: URL) {
            let path = PathText.path(url)
            guard seen.insert(path).inserted else { return }
            let name = (files.displayName(atPath: path) as NSString).deletingPathExtension
            items.append(SearchItem(url: URL(fileURLWithPath: path), name: name, kind: .app))
        }
        func entries(_ folder: URL) -> [URL] {
            (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        }
        for folder in folders {
            for entry in entries(folder) {
                if entry.pathExtension == "app" {
                    add(entry)
                } else {
                    for inner in entries(entry) where inner.pathExtension == "app" { add(inner) }
                }
            }
        }
        add(URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app", isDirectory: true))
        return items
    }
}
