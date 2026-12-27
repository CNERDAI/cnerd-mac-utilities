import XCTest
@testable import CNERDMacUtilities

final class PermissionTests: XCTestCase {
    func testAutomationAnswers() {
        XCTAssertEqual(AppPermission.automationStatus(code: 0), .granted)
        XCTAssertEqual(AppPermission.automationStatus(code: -1743), .denied)
        XCTAssertEqual(AppPermission.automationStatus(code: -1744), .notRequested)
        XCTAssertEqual(AppPermission.automationStatus(code: -600), .unknown)
    }

    func testAccessForSomeAppsIsNotShownAsAllowed() {
        XCTAssertEqual(AppPermission.accessibilityStatus(trusted: true, forAllApps: true), .granted)
        XCTAssertEqual(AppPermission.accessibilityStatus(trusted: true, forAllApps: false), .someApps)
        XCTAssertEqual(AppPermission.accessibilityStatus(trusted: false, forAllApps: false), .denied)
    }

    func testEveryPermissionHasInstructionsAndALink() {
        for permission in AppPermission.allCases {
            XCTAssertFalse(permission.steps.isEmpty)
            XCTAssertNotNil(permission.settingsPane.url)
        }
    }

    @MainActor
    func testDesktopFolderReportsItsState() {
        let permissions = PermissionsService()
        XCTAssertEqual(permissions.status(of: .desktopFolder), .unknown)
        permissions.note(.denied, for: .desktopFolder)
        XCTAssertEqual(permissions.status(of: .desktopFolder), .denied)
    }
}
