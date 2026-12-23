import Foundation

/// The pure rules for clearing Finder's Recent Folders list. Kept apart from the Accessibility
/// calls so they can be tested.
enum RecentFoldersRules {
    /// How often the list is cleared while the switch is on.
    static let clearInterval: TimeInterval = 24 * 60 * 60

    /// Finder's own command behind Clear Menu in Go > Recent Folders. macOS gives it as the menu
    /// line's Accessibility identifier. It is the same in every language, and the Clear Menu lines
    /// of other lists, such as Recent Items, have another one. Titles are never compared.
    static let clearCommand = "cmdClearRecentFolders:"
    /// Finder's command behind each folder in that menu.
    static let folderCommand = "cmdRecentFoldersItem:"

    /// One line of a menu, as Accessibility describes it.
    struct Line: Equatable, Sendable {
        var identifier: String?
    }

    enum Finding: Equatable, Sendable {
        /// Not the Recent Folders menu, or not one that can be told apart for certain.
        case notThisMenu
        /// The Recent Folders menu with nothing to clear.
        case empty
        /// The line to press, and how many folders the menu lists.
        case canClear(index: Int, folders: Int)
    }

    /// Looks for the Clear Menu line of Recent Folders among the lines of one menu.
    /// Only the folders decide whether there is something to clear. Finder may still show the line
    /// as disabled from when the list was empty, because it updates that when the menu opens.
    static func find(in lines: [Line]) -> Finding {
        let matches = lines.indices.filter { lines[$0].identifier == clearCommand }
        guard matches.count == 1, let index = matches.first else { return .notThisMenu }
        let folders = lines.filter { $0.identifier == folderCommand }.count
        guard folders > 0 else { return .empty }
        return .canClear(index: index, folders: folders)
    }

    /// True when the daily clearing is due. A date in the future, after the clock was set back, counts as due.
    static func isClearDue(lastClear: Date?, now: Date = Date()) -> Bool {
        guard let lastClear else { return true }
        return now.timeIntervalSince(lastClear) >= clearInterval || lastClear > now
    }
}
