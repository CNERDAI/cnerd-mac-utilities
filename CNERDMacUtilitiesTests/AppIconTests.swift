import XCTest
import AppKit
@testable import CNERDMacUtilities

/// The app icon is an Icon Composer file (`Resources/AppIcon.icon`). In the older format
/// (an `.appiconset`), macOS 26 and later show it on a light plate in the Dock. See
/// docs/FEASIBILITY.md, "This app's own icon on the taskbar".
final class AppIconTests: XCTestCase {
    func testTheAppIconIsBuiltFromTheIconComposerFile() throws {
        let app = Bundle(for: AppSettings.self)
        XCTAssertEqual(app.object(forInfoDictionaryKey: "CFBundleIconName") as? String, "AppIcon")
        // The classic icon for macOS 14 and 15, made from the same file.
        XCTAssertNotNil(app.url(forResource: "AppIcon", withExtension: "icns"))
        // The source sits in the project as an .icon, and no older icon set is left beside it.
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("CNERDMacUtilities/Resources")
        let fm = FileManager.default
        XCTAssertTrue(fm.fileExists(atPath: resources.appendingPathComponent("AppIcon.icon/icon.json").path))
        XCTAssertFalse(fm.fileExists(atPath: resources.appendingPathComponent("Assets.xcassets/AppIcon.appiconset").path))
        let json = try JSONSerialization.jsonObject(
            with: Data(contentsOf: resources.appendingPathComponent("AppIcon.icon/icon.json"))
        ) as? [String: Any]
        let layers = ((json?["groups"] as? [[String: Any]])?.first?["layers"] as? [[String: Any]]) ?? []
        XCTAssertEqual(layers.first?["image-name"] as? String, "Artwork.png")
        XCTAssertTrue(fm.fileExists(atPath: resources.appendingPathComponent("AppIcon.icon/Assets/Artwork.png").path))
    }
}
