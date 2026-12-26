import AppKit
import XCTest
@testable import CNERDMacUtilities

final class CopyPathEverywhereTests: XCTestCase {
    private func paths(_ urls: Set<URL>) -> Set<String> { Set(urls.map(PathText.path)) }

    func testEveryDiskAndShareIsNamedAndNotOnlyTheStartupDisk() {
        let volumes = ["/", "/Volumes/DEV SSD", "/Volumes/Share"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        XCTAssertEqual(paths(WatchedFolders.all(volumes: volumes)), ["/", "/Volumes/DEV SSD", "/Volumes/Share"])
    }

    func testTheStartupDiskIsThereWithNoOtherDisks() {
        XCTAssertEqual(paths(WatchedFolders.all(volumes: [])), ["/"])
    }

    func testOnlyFileAddressesAreNamed() {
        XCTAssertEqual(paths(WatchedFolders.all(volumes: [URL(string: "smb://server/share")!])), ["/"])
    }

    /// The names in Info.plist have to match the methods, or Finder shows lines that do nothing.
    @MainActor
    func testTheCloudServicesAreDeclaredAndAnswered() throws {
        let services = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "NSServices") as? [[String: Any]])
        XCTAssertEqual(services.count, 2)
        let provider = FinderServicesProvider()
        for service in services {
            let message = try XCTUnwrap(service["NSMessage"] as? String)
            XCTAssertTrue(provider.responds(to: Selector(message + ":userData:error:")), message)
            XCTAssertEqual(service["NSSendFileTypes"] as? [String], ["public.item"])
        }
    }

    @MainActor
    func testItemsComeOffThePasteboardInOrder() {
        let pasteboard = NSPasteboard(name: .init("ai.cnerd.tests.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.writeObjects([NSURL(fileURLWithPath: "/Users/a/b c.txt"), NSURL(fileURLWithPath: "/Applications", isDirectory: true)])
        XCTAssertEqual(PathText.fullPaths(of: FinderServicesProvider.items(on: pasteboard)), "/Users/a/b c.txt\n/Applications")
    }

    /// Finder draws this symbol on every disk in its sidebar. Without it, disks get the app's icon.
    func testTheSidebarSymbolIsThereAndExists() throws {
        let icons = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let name = try XCTUnwrap((icons["CFBundlePrimaryIcon"] as? [String: Any])?["CFBundleSymbolName"] as? String)
        XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil))
    }
}
