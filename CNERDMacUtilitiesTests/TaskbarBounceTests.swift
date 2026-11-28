import SwiftUI
import XCTest
@testable import CNERDMacUtilities

/// How a bouncing icon moves, and when it is back on the bar.
final class TaskbarBounceMotionTests: XCTestCase {
    private let period = TaskbarBounceMotion.period
    private let start = Date(timeIntervalSinceReferenceDate: 1000)

    func testIconStartsAndLandsOnTheBarAndPeaksHalfwayThrough() {
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: 0, height: 30), 0)
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: period / 2, height: 30), 30, accuracy: 0.001)
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: period, height: 30), 0, accuracy: 0.001)
        // The second trip is the same as the first.
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: period * 1.5, height: 30), 30, accuracy: 0.001)
        // It never goes below the bar or above its height.
        for step in 0...200 {
            let lift = TaskbarBounceMotion.lift(elapsed: Double(step) * period / 50, height: 30)
            XCTAssertGreaterThanOrEqual(lift, 0)
            XCTAssertLessThanOrEqual(lift, 30.0001)
        }
    }

    func testNothingMovesBeforeTheStartOrWithNoHeight() {
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: -1, height: 30), 0)
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: period / 2, height: 0), 0)
    }

    func testBounceThatIsOverStaysOnTheBar() {
        let end = start.addingTimeInterval(period)
        let bounce = TaskbarBounce(reason: .attention, start: start, end: end)
        XCTAssertGreaterThan(TaskbarBounceMotion.lift(of: bounce, at: start.addingTimeInterval(period / 2), height: 30), 29)
        XCTAssertEqual(TaskbarBounceMotion.lift(of: bounce, at: end, height: 30), 0)
        XCTAssertEqual(TaskbarBounceMotion.lift(of: bounce, at: end.addingTimeInterval(period / 2), height: 30), 0)
        // Without an end it keeps going.
        let endless = TaskbarBounce(reason: .launching, start: start, end: nil)
        XCTAssertGreaterThan(TaskbarBounceMotion.lift(of: endless, at: end.addingTimeInterval(period / 2), height: 30), 29)
    }

    func testBounceThatIsToldToStopEndsWhenTheIconNextTouchesTheBar() {
        // Told to stop in the middle of the third trip: it ends after three trips.
        let landing = TaskbarBounceMotion.landing(start: start, now: start.addingTimeInterval(period * 2.4))
        XCTAssertEqual(landing.timeIntervalSince(start), period * 3, accuracy: 0.0001)
        // The icon is on the bar at that moment.
        XCTAssertEqual(TaskbarBounceMotion.lift(elapsed: landing.timeIntervalSince(start), height: 30), 0, accuracy: 0.001)
    }

    func testEveryBounceMakesAtLeastOneFullTrip() {
        // An app that opened at once still bounces once.
        XCTAssertEqual(TaskbarBounceMotion.landing(start: start, now: start).timeIntervalSince(start), period, accuracy: 0.0001)
        XCTAssertEqual(TaskbarBounceMotion.end(start: start, bounces: 0).timeIntervalSince(start), period, accuracy: 0.0001)
        XCTAssertEqual(
            TaskbarBounceMotion.end(start: start, bounces: TaskbarBounceMotion.attentionBounces).timeIntervalSince(start),
            period * Double(TaskbarBounceMotion.attentionBounces), accuracy: 0.0001
        )
    }

    func testBounceHeightFollowsTheIconWithinLimits() {
        XCTAssertEqual(TaskbarBounceMotion.height(iconSize: 32), 24)
        XCTAssertEqual(TaskbarBounceMotion.height(iconSize: 8), 12, "A tiny icon still visibly leaves the bar")
        XCTAssertEqual(TaskbarBounceMotion.height(iconSize: 200), 44, "A huge icon does not fly across the screen")
    }
}

/// Which apps have something new, going by the badges the Dock shows.
final class DockBadgeTests: XCTestCase {
    func testNewBadgeAndHigherCountMeanSomethingNew() {
        let old = ["mail": "3", "chat": "1", "notes": "7"]
        let new = ["mail": "5", "chat": "1", "notes": "2", "music": "1"]
        XCTAssertEqual(DockBadges.raised(from: old, to: new), ["mail", "music"])
    }

    func testBadgeThatWentDownOrAwayIsNotNew() {
        XCTAssertEqual(DockBadges.raised(from: ["mail": "5"], to: ["mail": "4"]), [])
        XCTAssertEqual(DockBadges.raised(from: ["mail": "5"], to: [:]), [])
        XCTAssertEqual(DockBadges.raised(from: ["mail": "5"], to: ["mail": ""]), [])
    }

    func testBadgeThatIsNotANumberCountsWhenItChanges() {
        XCTAssertEqual(DockBadges.raised(from: ["chat": "•"], to: ["chat": "•"]), [])
        XCTAssertEqual(DockBadges.raised(from: ["chat": "•"], to: ["chat": "!"]), ["chat"])
        XCTAssertEqual(DockBadges.raised(from: ["chat": "•"], to: ["chat": "2"]), ["chat"])
    }

    func testCountsReadWithSeparators() {
        XCTAssertEqual(DockBadges.count("12"), 12)
        XCTAssertEqual(DockBadges.count("1,204"), 1204)
        XCTAssertNil(DockBadges.count("•"))
        XCTAssertNil(DockBadges.count("99+"))
        XCTAssertNil(DockBadges.count(""))
        XCTAssertEqual(DockBadges.raised(from: ["mail": "999"], to: ["mail": "1,000"]), ["mail"])
    }

    func testLabelsAreTrimmedAndLongOnesAreCut() {
        XCTAssertEqual(DockBadges.label(" 3 "), "3")
        XCTAssertNil(DockBadges.label("  "))
        XCTAssertNil(DockBadges.label(nil))
        XCTAssertEqual(DockBadges.display("1204"), "1204")
        XCTAssertEqual(DockBadges.display("12045"), "120…")
    }
}

/// Where the window with the bouncing icons sits, next to its taskbar.
final class TaskbarBounceLayoutTests: XCTestCase {
    private let headroom: CGFloat = 30

    func testWindowCoversTheBarAndGrowsTowardTheMiddleOfTheScreen() {
        // Screen coordinates, with y growing upward.
        let bottom = CGRect(x: 0, y: 0, width: 1500, height: 50)
        XCTAssertEqual(
            TaskbarLayout.bounceOverlayFrame(bar: bottom, position: .bottom, headroom: headroom),
            CGRect(x: 0, y: 0, width: 1500, height: 80)
        )
        let top = CGRect(x: 0, y: 900, width: 1500, height: 50)
        XCTAssertEqual(
            TaskbarLayout.bounceOverlayFrame(bar: top, position: .top, headroom: headroom),
            CGRect(x: 0, y: 870, width: 1500, height: 80)
        )
        let left = CGRect(x: 0, y: 0, width: 60, height: 900)
        XCTAssertEqual(
            TaskbarLayout.bounceOverlayFrame(bar: left, position: .left, headroom: headroom),
            CGRect(x: 0, y: 0, width: 90, height: 900)
        )
        let right = CGRect(x: 1440, y: 0, width: 60, height: 900)
        XCTAssertEqual(
            TaskbarLayout.bounceOverlayFrame(bar: right, position: .right, headroom: headroom),
            CGRect(x: 1410, y: 0, width: 90, height: 900)
        )
    }

    func testIconStartsOnItsSpotAndLeavesAwayFromTheScreenEdge() {
        // Measured from the top left of the window, with y growing downward.
        XCTAssertEqual(TaskbarLayout.bounceIconShift(position: .bottom, headroom: headroom), CGSize(width: 0, height: 30))
        XCTAssertEqual(TaskbarLayout.bounceIconShift(position: .right, headroom: headroom), CGSize(width: 30, height: 0))
        XCTAssertEqual(TaskbarLayout.bounceIconShift(position: .top, headroom: headroom), .zero)
        XCTAssertEqual(TaskbarLayout.bounceIconShift(position: .left, headroom: headroom), .zero)

        XCTAssertEqual(TaskbarLayout.bounceDirection(position: .bottom), CGVector(dx: 0, dy: -1), "Up")
        XCTAssertEqual(TaskbarLayout.bounceDirection(position: .top), CGVector(dx: 0, dy: 1), "Down")
        XCTAssertEqual(TaskbarLayout.bounceDirection(position: .left), CGVector(dx: 1, dy: 0), "To the right")
        XCTAssertEqual(TaskbarLayout.bounceDirection(position: .right), CGVector(dx: -1, dy: 0), "To the left")
    }

    func testThereIsRoomForTheWholeBounce() {
        for size in [16.0, 26, 48, 72] as [CGFloat] {
            XCTAssertGreaterThan(TaskbarLayout.bounceHeadroom(iconSize: size), TaskbarBounceMotion.height(iconSize: size))
        }
    }
}

/// The windows of the taskbar, and the choosers it opens.
@MainActor
final class TaskbarWindowTests: XCTestCase {
    /// A taskbar window sets its own frame, so its hosting view must leave the window's size alone.
    func testTaskbarWindowsDoNotLetSwiftUISizeThem() throws {
        let bar = TaskbarPanel(rootView: Color.clear)
        let barHost = try XCTUnwrap(bar.hostingView)
        XCTAssertEqual(barHost.sizingOptions, [])
        // A hosting view that is the content view resizes its window on its own. That is what
        // made version 1.4.0 quit in the middle of a drag.
        XCTAssertFalse(bar.contentView is NSHostingView<AnyView>)
        XCTAssertTrue(barHost.superview === bar.contentView)
        bar.setFrame(NSRect(x: 0, y: 0, width: 300, height: 50), display: true)
        XCTAssertEqual(barHost.frame.size, CGSize(width: 300, height: 50), "It still fills the window")

        let overlay = TaskbarBouncePanel(rootView: Color.clear)
        let overlayHost = try XCTUnwrap(overlay.hostingView)
        XCTAssertEqual(overlayHost.sizingOptions, [])
        XCTAssertFalse(overlay.contentView is NSHostingView<AnyView>)
        XCTAssertTrue(overlay.ignoresMouseEvents, "The window with the bouncing icons never takes a click")
        XCTAssertGreaterThan(overlay.level.rawValue, bar.level.rawValue, "The bouncing icon covers the spot it left")
    }

    /// Version 1.4.0 quit when an app was dragged out of the Hidden Apps pop-up: SwiftUI asked
    /// for another constraints update in the middle of one, which AppKit does not allow.
    /// The request is now held back and made on the next turn.
    func testRequestInTheMiddleOfAConstraintsUpdateWaitsForTheNextTurn() async throws {
        let panel = TaskbarPanel(rootView: Color.clear)
        panel.alphaValue = 0
        panel.setFrame(NSRect(x: 0, y: 0, width: 200, height: 40), display: true)
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }
        let host = try XCTUnwrap(panel.hostingView)
        try await Task.sleep(for: .milliseconds(100))

        // Outside an update the request goes straight through.
        host.needsUpdateConstraints = true
        XCTAssertFalse(host.hasHeldBackUpdate)
        try await Task.sleep(for: .milliseconds(100))

        host.duringConstraintsPass {
            XCTAssertTrue(host.isInConstraintsPass)
            host.needsUpdateConstraints = true
            host.needsUpdateConstraints = true
            XCTAssertTrue(host.hasHeldBackUpdate, "Held back, not passed on to AppKit")
        }
        XCTAssertFalse(host.isInConstraintsPass)

        // It is made once the update is over.
        for _ in 0..<50 where host.hasHeldBackUpdate {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(host.hasHeldBackUpdate)
    }

    /// Version 1.4.0 opened the Add Icons chooser behind the windows of the app in front.
    func testChoosersAndMessagesOpenAboveNormalWindowsAndTheTaskbar() {
        let window = NSPanel()
        FrontModal.prepare(window)
        XCTAssertEqual(window.level, FrontModal.level)
        XCTAssertGreaterThan(window.level.rawValue, NSWindow.Level.normal.rawValue)
        XCTAssertGreaterThan(window.level.rawValue, TaskbarPanel(rootView: Color.clear).level.rawValue)
        XCTAssertFalse(window.hidesOnDeactivate)
    }

    func testIconSpotsAreKeptPerApp() {
        let frames = TaskbarIconFrames()
        frames.set("mail", frame: CGRect(x: 10, y: 5, width: 26, height: 26), icon: nil)
        frames.set("chat", frame: CGRect(x: 50, y: 5, width: 26, height: 26), icon: nil)
        XCTAssertEqual(frames.entries["mail"]?.frame.minX, 10)
        frames.set("mail", frame: CGRect(x: 90, y: 5, width: 26, height: 26), icon: nil)
        XCTAssertEqual(frames.entries["mail"]?.frame.minX, 90)
        frames.remove("mail")
        XCTAssertNil(frames.entries["mail"])
        XCTAssertEqual(frames.entries.count, 1)
    }

    func testBounceAndBadgeSwitchesAreOnAtFirstAndAreSaved() {
        let suite = "ai.cnerd.MacUtilities.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = AppSettings(defaults: defaults)
        XCTAssertTrue(first.taskbarBounceIcons)
        XCTAssertTrue(first.taskbarShowBadges)
        first.taskbarBounceIcons = false
        first.taskbarShowBadges = false

        let second = AppSettings(defaults: defaults)
        XCTAssertFalse(second.taskbarBounceIcons)
        XCTAssertFalse(second.taskbarShowBadges)
        // They travel in a settings file.
        XCTAssertEqual(second.snapshot().taskbarBounceIcons, false)
        XCTAssertEqual(second.snapshot().taskbarShowBadges, false)
        first.taskbarBounceIcons = true
        first.apply(second.snapshot())
        XCTAssertFalse(first.taskbarBounceIcons)
    }
}
