import CoreGraphics
import Foundation

/// One icon bouncing on the taskbar, the way an icon bounces in the Dock.
struct TaskbarBounce: Equatable, Sendable {
    enum Reason: Equatable, Sendable {
        /// The app is opening. The icon bounces until the app has opened.
        case launching
        /// The app has something new, such as a badge that went up. The icon bounces a few times.
        case attention
        /// This app is waiting for an answer in a window. The icon bounces until the app is in front.
        case waiting
        /// The app's icon is bouncing in the Dock, the way an app asks for attention when it needs
        /// you. The icon bounces for as long as the Dock's does.
        case dockAttention
    }

    var reason: Reason
    /// When the icon first left the bar.
    var start: Date
    /// When the icon is back on the bar for good. Nil while the bounce has no end yet.
    var end: Date?
}

/// How a bouncing icon moves. Pure numbers, so the taskbar and the tests use the same ones.
enum TaskbarBounceMotion {
    /// One trip up and back down, in seconds.
    static let period: TimeInterval = 0.64
    /// How many times an icon bounces when its app has something new.
    static let attentionBounces = 3
    /// An app that has not opened after this long stops bouncing.
    static let launchTimeout: TimeInterval = 20
    /// A window of this app has to wait this long in the background before the icon bounces.
    static let waitingDelay: TimeInterval = 0.7

    /// How high an icon of a given size goes.
    static func height(iconSize: CGFloat) -> CGFloat {
        min(max(iconSize * 0.75, 12), 44)
    }

    /// How far the icon is off the bar. It leaves fast, slows at the top, and comes back
    /// fast, like something thrown up in the air.
    static func lift(elapsed: TimeInterval, height: CGFloat) -> CGFloat {
        guard elapsed > 0, height > 0 else { return 0 }
        let phase = (elapsed / period).truncatingRemainder(dividingBy: 1)
        return height * CGFloat(4 * phase * (1 - phase))
    }

    /// How far a bouncing icon is off the bar at a moment. Zero before its start and after its end.
    static func lift(of bounce: TaskbarBounce, at now: Date, height: CGFloat) -> CGFloat {
        if let end = bounce.end, now >= end { return 0 }
        return lift(elapsed: now.timeIntervalSince(bounce.start), height: height)
    }

    /// The next moment the icon touches the bar. A bounce that is told to stop ends here, so
    /// the icon never jumps back from the air. Every bounce makes at least one full trip.
    static func landing(start: Date, now: Date) -> Date {
        let trips = max((now.timeIntervalSince(start) / period).rounded(.up), 1)
        return start.addingTimeInterval(trips * period)
    }

    /// When a bounce that makes a set number of trips is over.
    static func end(start: Date, bounces: Int) -> Date {
        start.addingTimeInterval(Double(max(bounces, 1)) * period)
    }
}

/// Rules for telling which apps bounce in the Dock.
///
/// macOS does not tell other apps when an app asks for attention, and the Dock does not announce
/// it either. But while an icon bounces, the Dock reports that icon's frame moving away from the
/// row the other icons rest on (measured on macOS 27.2.1, with the Dock showing and hidden).
/// Comparing each icon's outer edge with the others' tells the bouncing ones apart. Hover
/// magnification grows icons away from the screen edge, so their outer edge stays put.
enum DockBounces {
    /// How far an icon has to be off the row to count as bouncing, in points.
    static let threshold: CGFloat = 3
    /// How long an app counts as still bouncing after the Dock last showed it in the air. The
    /// Dock rests about a second between bounces.
    static let holdTime: TimeInterval = 1.6

    struct Item: Equatable, Sendable {
        var id: String
        /// The item's frame as the Accessibility API gives it, with y growing downward.
        var frame: CGRect
        var isRunning: Bool
    }

    /// The running apps whose Dock icon is off the row the others rest on.
    static func bouncing(_ items: [Item], dockEdge: DockPosition) -> Set<String> {
        guard items.count >= 2 else { return [] }
        func outerEdge(_ frame: CGRect) -> CGFloat {
            switch dockEdge {
            case .bottom: frame.maxY
            case .left: frame.minX
            case .right: frame.maxX
            }
        }
        let edges = items.map { outerEdge($0.frame) }.sorted()
        let resting = edges[edges.count / 2]
        return Set(items.filter { $0.isRunning && abs(outerEdge($0.frame) - resting) > threshold }.map(\.id))
    }
}

/// Rules for the badges the Dock shows on app icons, such as the unread count on Mail.
enum DockBadges {
    /// The apps whose badge is new or went up between two looks at the Dock. Those apps have
    /// something new. A badge that went down or went away does not count: the person read
    /// something, possibly on another device.
    static func raised(from old: [String: String], to new: [String: String]) -> Set<String> {
        var result = Set<String>()
        for (id, label) in new where !label.isEmpty {
            guard let before = old[id], !before.isEmpty else {
                result.insert(id)
                continue
            }
            guard before != label else { continue }
            if let was = count(before), let now = count(label) {
                if now > was { result.insert(id) }
            } else {
                // Not numbers, for example a dot. Any change counts.
                result.insert(id)
            }
        }
        return result
    }

    /// The number a badge shows, or nil when it is not a number. "1,204" counts as 1204.
    static func count(_ label: String) -> Int? {
        let digits = label.filter { !$0.isWhitespace && $0 != "," && $0 != "." }
        guard !digits.isEmpty, digits.allSatisfy(\.isNumber) else { return nil }
        return Int(digits)
    }

    /// The badge text as the Dock gave it, trimmed. Nil when there is nothing to show.
    static func label(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// The text a taskbar badge shows. A long label is cut, so the badge stays on its icon.
    static func display(_ label: String) -> String {
        label.count <= 4 ? label : String(label.prefix(3)) + "…"
    }
}
