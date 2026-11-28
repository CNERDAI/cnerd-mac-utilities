import AppKit
import ApplicationServices

/// Reads the badges the macOS Dock shows on its app icons, such as the unread count on Mail.
///
/// macOS has no public way to ask another app for its badge, and no way to hear that another
/// app asked for attention. The Dock does describe its icons to the Accessibility API, and that
/// description includes the badge text. The attribute names below are the Dock's own and are
/// not documented by Apple, so anything unexpected reads as "no badge".
///
/// Needs the Accessibility permission. The Dock keeps running, and keeps its badges, while it
/// is hidden or turned off. See docs/FEASIBILITY.md.
@MainActor
final class DockBadgeReader {
    private static let badgeAttribute = "AXStatusLabel"
    private static let urlAttribute = "AXURL"
    private static let appItemSubrole = "AXApplicationDockItem"
    /// How long to wait for the Dock to answer. Keeps a busy Dock from freezing this app.
    private static let messagingTimeout: Float = 0.5

    /// The bundle identifier of each app the Dock has shown, so an app's Info.plist is read once.
    private var bundleIDs: [URL: String] = [:]
    /// The Dock's app icons from the last full look, with their bundle identifiers. Looking for
    /// bouncing icons only reads where these are, which is much quicker than a full look.
    private var appItems: [(element: AXUIElement, id: String, isRunning: Bool)] = []
    /// When the Dock's icons were last listed. The list is renewed every few seconds.
    private var appItemsListedAt: Date?
    private static let appItemsMaxAge: TimeInterval = 2

    /// The badge of every app in the Dock that shows one, by bundle identifier.
    /// Nil when the Dock could not be read, for example without the Accessibility permission.
    func badges() -> [String: String]? {
        guard AXIsProcessTrusted(),
              let dock = NSRunningApplication.runningApplications(withBundleIdentifier: DockInfo.domain).first
        else { return nil }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(app, Self.messagingTimeout)
        guard let lists = children(of: app) else { return nil }

        var result: [String: String] = [:]
        var items: [(element: AXUIElement, id: String, isRunning: Bool)] = []
        let names = [kAXSubroleAttribute as String, Self.badgeAttribute, Self.urlAttribute, Self.runningAttribute]
        for list in lists {
            for item in children(of: list) ?? [] {
                guard let values = attributes(item, names), values.count == names.count,
                      values[0] as? String == Self.appItemSubrole,
                      let url = (values[2] as? NSURL) as URL?,
                      let id = bundleID(for: url)
                else { continue }
                items.append((item, id, (values[3] as? NSNumber)?.boolValue ?? false))
                if let label = DockBadges.label(values[1] as? String) { result[id] = label }
            }
        }
        appItems = items
        appItemsListedAt = Date()
        return result
    }

    /// The apps whose icon is bouncing in the Dock right now. See `DockBounces`.
    /// Nil when the Dock could not be read, for example without the Accessibility permission.
    func bouncingApps(dockEdge: DockPosition) -> Set<String>? {
        guard AXIsProcessTrusted() else { return nil }
        // The icons move when apps open and quit, so the list is renewed now and then.
        if appItemsListedAt.map({ Date().timeIntervalSince($0) > Self.appItemsMaxAge }) ?? true {
            guard badges() != nil else { return nil }
        }
        // Only a running app can bounce, so only those icons are read: about half the Dock.
        // The others are only needed when too few apps run to compare with.
        let running = appItems.filter(\.isRunning)
        let read = running.count >= 2 ? running : appItems
        let names = [kAXPositionAttribute as String, kAXSizeAttribute as String]
        var items: [DockBounces.Item] = []
        for (element, id, isRunning) in read {
            guard let values = attributes(element, names), values.count == names.count,
                  let position = Self.point(values[0]), let size = Self.size(values[1])
            else { continue }
            items.append(DockBounces.Item(id: id, frame: CGRect(origin: position, size: size), isRunning: isRunning))
        }
        return DockBounces.bouncing(items, dockEdge: dockEdge)
    }

    private static let runningAttribute = "AXIsApplicationRunning"

    private static func point(_ value: AnyObject) -> CGPoint? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        // swiftlint:disable:next force_cast
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    private static func size(_ value: AnyObject) -> CGSize? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        // swiftlint:disable:next force_cast
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    private func bundleID(for url: URL) -> String? {
        if let known = bundleIDs[url] { return known }
        guard let id = Bundle(url: url)?.bundleIdentifier else { return nil }
        bundleIDs[url] = id
        return id
    }

    private func children(of element: AXUIElement) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else { return nil }
        return value as? [AXUIElement]
    }

    /// Several attributes of one element in one round trip. An attribute the element does not
    /// have comes back as an error value, which is none of the types the caller asks for.
    private func attributes(_ element: AXUIElement, _ names: [String]) -> [AnyObject]? {
        var values: CFArray?
        let result = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, AXCopyMultipleAttributeOptions(), &values)
        guard result == .success else { return nil }
        return values as [AnyObject]?
    }
}
