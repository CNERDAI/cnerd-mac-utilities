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
        let names = [kAXSubroleAttribute as String, Self.badgeAttribute, Self.urlAttribute]
        for list in lists {
            for item in children(of: list) ?? [] {
                guard let values = attributes(item, names), values.count == names.count,
                      values[0] as? String == Self.appItemSubrole,
                      let label = DockBadges.label(values[1] as? String),
                      let url = (values[2] as? NSURL) as URL?,
                      let id = bundleID(for: url)
                else { continue }
                result[id] = label
            }
        }
        return result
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
