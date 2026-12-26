import AppKit

/// Answers the two Finder services, Copy Path (Cloud) and Copy Path with File Name (Cloud).
///
/// Inside iCloud Drive, OneDrive, and other cloud folders Finder leaves out the menu of every
/// Finder extension except the cloud service's own, so the lines from `CNERDFinderSync` cannot
/// show there. Services do. They are declared in project.yml (NSServices). Finder hands over the
/// addresses of the chosen items, and a file that is only in the cloud is not downloaded.
@MainActor
final class FinderServicesProvider: NSObject {
    @objc func copyPath(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        copy(PathText.folders(of: Self.items(on: pasteboard)), error: error)
    }

    @objc func copyFullPath(_ pasteboard: NSPasteboard, userData: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        copy(PathText.fullPaths(of: Self.items(on: pasteboard)), error: error)
    }

    static func items(on pasteboard: NSPasteboard) -> [URL] {
        let found = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [NSURL] ?? []
        // Finder can give an address that names the item by number. This turns it into a path.
        return found.compactMap { $0.filePathURL }
    }

    private func copy(_ text: String, error: AutoreleasingUnsafeMutablePointer<NSString>) {
        guard !text.isEmpty else {
            error.pointee = "Finder did not say which items were chosen."
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
