import Foundation

/// The text the Copy Path items put on the clipboard.
///
/// Shared by the Finder extension, which runs the menu, and the app, whose tests check these rules.
/// Paths are plain POSIX paths with no quotes and no escaping, the same as Finder's own
/// "Copy as Pathname". Several items give one path per line.
enum PathText {
    /// Copy Path: the folder each item is in, each folder once, in the order of the items.
    /// For a folder that was right-clicked, that is the folder it sits in.
    static func folders(of urls: [URL]) -> String {
        var seen = Set<String>()
        var lines: [String] = []
        for url in urls {
            let folder = parentPath(of: url)
            if seen.insert(folder).inserted { lines.append(folder) }
        }
        return lines.joined(separator: "\n")
    }

    /// Copy Path with File Name: the full path of each item, its name included.
    static func fullPaths(of urls: [URL]) -> String {
        urls.map(path).joined(separator: "\n")
    }

    /// The path of an item, tidied, without the slash Finder puts after a folder.
    static func path(_ url: URL) -> String {
        var text = url.standardizedFileURL.path(percentEncoded: false)
        while text.count > 1, text.hasSuffix("/") { text.removeLast() }
        return text.isEmpty ? "/" : text
    }

    /// The folder an item is in. The top of the disk is its own folder.
    static func parentPath(of url: URL) -> String {
        let full = path(url)
        guard full != "/" else { return "/" }
        let parent = (full as NSString).deletingLastPathComponent
        return parent.isEmpty ? "/" : parent
    }
}
