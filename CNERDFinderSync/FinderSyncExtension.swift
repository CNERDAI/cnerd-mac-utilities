import AppKit
import FinderSync

/// Adds Copy Path and Copy Path with File Name to Finder's right-click menu.
///
/// A Finder Sync extension is the only public way to add items to Finder's own right-click menu.
/// Finder decides where in the menu they go. This extension runs inside Apple's sandbox. It reads
/// nothing on disk and sends nothing anywhere: Finder hands it the items that were right-clicked,
/// and it puts their paths on the clipboard. Finder does not show this menu inside iCloud Drive and
/// other cloud folders. `FinderServicesProvider` in the app covers those.
final class FinderSyncExtension: FIFinderSync {
    override init() {
        super.init()
        watchEverything()
        // Disks and network shares come and go while Finder runs.
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            center.addObserver(self, selector: #selector(volumesChanged(_:)), name: name, object: nil)
        }
    }

    @objc private func volumesChanged(_ note: Notification) {
        watchEverything()
    }

    /// The startup disk and every disk, disk image, and network share that is connected now.
    private func watchEverything() {
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: .skipHiddenVolumes) ?? []
        FIFinderSyncController.default().directoryURLs = WatchedFolders.all(volumes: volumes)
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let menu = NSMenu(title: "")
        switch menuKind {
        case .contextualMenuForItems:
            menu.addItem(Self.item("Copy Path", #selector(copyFolderPath(_:))))
            menu.addItem(Self.item("Copy Path with File Name", #selector(copyFullPath(_:))))
        case .contextualMenuForContainer:
            // A right-click on the empty part of a window: the folder that window shows.
            menu.addItem(Self.item("Copy Path", #selector(copyWindowFolderPath(_:))))
        default:
            return nil
        }
        return menu
    }

    @objc func copyFolderPath(_ sender: AnyObject?) {
        copy(PathText.folders(of: chosenItems()))
    }

    @objc func copyFullPath(_ sender: AnyObject?) {
        copy(PathText.fullPaths(of: chosenItems()))
    }

    @objc func copyWindowFolderPath(_ sender: AnyObject?) {
        guard let folder = FIFinderSyncController.default().targetedURL() else { return }
        copy(PathText.path(folder))
    }

    /// The items that were right-clicked. Finder gives the selection, or the one item under
    /// the pointer when nothing was selected.
    private func chosenItems() -> [URL] {
        let controller = FIFinderSyncController.default()
        let selected = controller.selectedItemURLs() ?? []
        if !selected.isEmpty { return selected }
        return controller.targetedURL().map { [$0] } ?? []
    }

    private func copy(_ text: String) {
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    /// Finder sends the action to this extension, so the item needs no target.
    private static func item(_ title: String, _ action: Selector) -> NSMenuItem {
        NSMenuItem(title: title, action: action, keyEquivalent: "")
    }
}
