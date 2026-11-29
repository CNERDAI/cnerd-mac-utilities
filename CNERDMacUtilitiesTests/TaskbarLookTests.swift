import XCTest
@testable import CNERDMacUtilities

/// Version 1.6.0: the Look and Spacing settings, Fit to Icons, the Applications button switch,
/// names on hover, and icons that bounce while they bounce in the Dock.
@MainActor
final class TaskbarLookSettingsTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, () -> Void) {
        let suite = "ai.cnerd.MacUtilities.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (defaults, { defaults.removePersistentDomain(forName: suite) })
    }

    func testAFreshSetupLooksLikeTheWindowsTaskbar() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.taskbarMetrics, .standard)
        XCTAssertEqual(settings.taskbarStyle, .windows)
        XCTAssertEqual(settings.taskbarCornerStyle, .square)
        XCTAssertTrue(settings.taskbarShowApplicationsButton)
        XCTAssertTrue(settings.taskbarHoverNames)
    }

    func testTheStandardSpacingIsTheSpacingFromBeforeTheSliders() {
        XCTAssertEqual(TaskbarMetrics.standard.iconSpacing, 4)
        XCTAssertEqual(TaskbarMetrics.standard.barPadding, 5)
        XCTAssertEqual(TaskbarMetrics.standard.endPadding, 10)
        XCTAssertEqual(TaskbarMetrics.standard.edgeGap, 0)
        XCTAssertEqual(TaskbarMetrics.standard.cornerRadius, 0)
        XCTAssertEqual(TaskbarMetrics.standard.lengthMode, .full)
        XCTAssertEqual(TaskbarMetrics.standard.alignment, .start)
    }

    func testARoundedTaskbarFromAnOlderVersionKeepsItsLook() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        defaults.set("rounded", forKey: "taskbar.cornerStyle")

        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.taskbarMetrics, .legacyRounded)
        XCTAssertEqual(settings.taskbarStyle, .custom)
        XCTAssertEqual(settings.taskbarCornerStyle, .rounded)

        // The carry-over runs once. A change made afterwards stays.
        settings.taskbarEdgeGap = 0
        settings.taskbarCornerRadius = 0
        let again = AppSettings(defaults: defaults)
        XCTAssertEqual(again.taskbarEdgeGap, 0)
        XCTAssertEqual(again.taskbarCornerRadius, 0)
    }

    func testASquareTaskbarFromAnOlderVersionIsTheWindowsStyle() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        defaults.set("square", forKey: "taskbar.cornerStyle")
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.taskbarMetrics, .standard)
        XCTAssertEqual(settings.taskbarStyle, .windows)
    }

    func testAnOlderVersionStillReadsACloseMatch() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        settings.taskbarCornerRadius = 20
        XCTAssertEqual(defaults.string(forKey: "taskbar.cornerStyle"), "rounded")
        settings.taskbarCornerRadius = 0
        XCTAssertEqual(defaults.string(forKey: "taskbar.cornerStyle"), "square")
        settings.taskbarEdgeGap = 3
        XCTAssertEqual(defaults.string(forKey: "taskbar.cornerStyle"), "rounded")
    }

    func testSettingsOutOfRangeAreBroughtIntoRange() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        defaults.set(999.0, forKey: "taskbar.iconSpacing")
        defaults.set(-5.0, forKey: "taskbar.endPadding")
        defaults.set(Double.nan, forKey: "taskbar.cornerRadius")
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.taskbarIconSpacing, TaskbarMetrics.iconSpacingRange.upperBound)
        XCTAssertEqual(settings.taskbarEndPadding, TaskbarMetrics.endPaddingRange.lowerBound)
        XCTAssertEqual(settings.taskbarCornerRadius, TaskbarMetrics.cornerRadiusRange.lowerBound)
    }

    func testTheAppleDockStyleSetsTheLookAndLeavesTheAppsAlone() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        settings.taskbarIconPoints = 40
        settings.taskbarPosition = .left
        settings.taskbarPinnedApps = ["com.apple.Safari"]

        settings.applyStyle(.apple)
        XCTAssertEqual(settings.taskbarStyle, .apple)
        XCTAssertEqual(settings.taskbarMetrics, .apple(iconSize: 40))
        XCTAssertEqual(settings.taskbarLengthMode, .fit)
        XCTAssertEqual(settings.taskbarAlignment, .center)
        XCTAssertFalse(settings.taskbarShowApplicationsButton)
        XCTAssertFalse(settings.taskbarShowAppNames)
        XCTAssertTrue(settings.taskbarHoverNames)
        XCTAssertEqual(settings.taskbarIconPoints, 40)
        XCTAssertEqual(settings.taskbarPosition, .left)
        XCTAssertEqual(settings.taskbarPinnedApps, ["com.apple.Safari"])

        settings.applyStyle(.windows)
        XCTAssertEqual(settings.taskbarMetrics, .standard)
        XCTAssertTrue(settings.taskbarShowApplicationsButton)
        XCTAssertEqual(settings.taskbarStyle, .windows)
    }

    func testChoosingAStyleAnnouncesTheChangeOnce() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        let announced = expectation(forNotification: .appSettingsDidChange, object: nil)
        announced.expectedFulfillmentCount = 1
        announced.assertForOverFulfill = true
        settings.applyStyle(.apple)
        wait(for: [announced], timeout: 1)
    }

    func testEachStyleKeepsWhatWasChangedWhileItWasChosen() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)

        // Windows Taskbar, changed by hand. It stays Windows Taskbar.
        settings.taskbarIconSpacing = 12
        settings.taskbarAlignment = .center
        XCTAssertEqual(settings.taskbarStyle, .windows)

        // Apple Dock starts as the Dock look, then gets its own changes.
        settings.applyStyle(.apple)
        XCTAssertEqual(settings.taskbarMetrics, .apple(iconSize: CGFloat(settings.taskbarIconPoints)))
        settings.taskbarCornerRadius = 30
        settings.taskbarEdgeGap = 10

        // Custom starts as a copy of the look in use, then gets its own changes.
        settings.applyStyle(.custom)
        XCTAssertEqual(settings.taskbarCornerRadius, 30)
        settings.taskbarBarPadding = 15
        settings.taskbarShowApplicationsButton = true

        // Each one comes back as it was left.
        settings.applyStyle(.windows)
        XCTAssertEqual(settings.taskbarIconSpacing, 12)
        XCTAssertEqual(settings.taskbarAlignment, .center)
        XCTAssertEqual(settings.taskbarCornerRadius, 0)
        XCTAssertTrue(settings.taskbarShowApplicationsButton)

        settings.applyStyle(.apple)
        XCTAssertEqual(settings.taskbarCornerRadius, 30)
        XCTAssertEqual(settings.taskbarEdgeGap, 10)
        XCTAssertEqual(settings.taskbarLengthMode, .fit)
        XCTAssertFalse(settings.taskbarShowApplicationsButton)

        settings.applyStyle(.custom)
        XCTAssertEqual(settings.taskbarBarPadding, 15)
        XCTAssertEqual(settings.taskbarCornerRadius, 30)
        XCTAssertTrue(settings.taskbarShowApplicationsButton)

        // And after a restart.
        let again = AppSettings(defaults: defaults)
        XCTAssertEqual(again.taskbarStyle, .custom)
        XCTAssertEqual(again.taskbarBarPadding, 15)
        again.applyStyle(.windows)
        XCTAssertEqual(again.taskbarIconSpacing, 12)
        again.applyStyle(.apple)
        XCTAssertEqual(again.taskbarCornerRadius, 30)
    }

    func testResetPutsOnlyTheChosenStyleBack() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        XCTAssertFalse(settings.canResetStyle, "Nothing to reset on a fresh setup")
        settings.taskbarIconSpacing = 12
        XCTAssertTrue(settings.canResetStyle)
        settings.applyStyle(.apple)
        settings.taskbarCornerRadius = 30

        settings.resetStyle()
        XCTAssertEqual(settings.taskbarStyle, .apple)
        XCTAssertEqual(settings.taskbarMetrics, .apple(iconSize: CGFloat(settings.taskbarIconPoints)))
        XCTAssertFalse(settings.canResetStyle)

        settings.applyStyle(.windows)
        XCTAssertEqual(settings.taskbarIconSpacing, 12, "Resetting Apple Dock leaves Windows Taskbar alone")
        settings.resetStyle()
        XCTAssertEqual(settings.taskbarMetrics, .standard)
        XCTAssertTrue(settings.taskbarShowApplicationsButton)

        settings.applyStyle(.custom)
        settings.taskbarEdgeGap = 20
        settings.resetStyle()
        XCTAssertEqual(settings.taskbarStyle, .custom)
        XCTAssertEqual(settings.taskbarMetrics, .standard, "Custom resets to the Windows numbers")
    }

    func testTheLookInUseIsKeptWhenStylesStartBeingRemembered() {
        // A Mac that ran 1.6.0 has a style and sliders but nothing remembered per style yet.
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        defaults.set("apple", forKey: "taskbar.style")
        defaults.set(22.0, forKey: "taskbar.cornerRadius")
        defaults.set("fit", forKey: "taskbar.lengthMode")
        let settings = AppSettings(defaults: defaults)
        XCTAssertEqual(settings.taskbarStyle, .apple)
        XCTAssertEqual(settings.taskbarCornerRadius, 22)
        settings.applyStyle(.windows)
        settings.applyStyle(.apple)
        XCTAssertEqual(settings.taskbarCornerRadius, 22, "The look from before is what Apple Dock remembers")
        XCTAssertEqual(settings.taskbarLengthMode, .fit)
    }

    func testTheNewSettingsTravelInAFile() {
        let (sourceDefaults, cleanUpSource) = makeDefaults()
        let (targetDefaults, cleanUpTarget) = makeDefaults()
        defer { cleanUpSource(); cleanUpTarget() }
        let source = AppSettings(defaults: sourceDefaults)
        let target = AppSettings(defaults: targetDefaults)
        source.taskbarIconSpacing = 9
        source.applyStyle(.apple)
        source.applyStyle(.custom)
        source.taskbarIconSpacing = 7
        source.taskbarAlignment = .end
        source.taskbarHoverNames = false

        let snapshot = source.snapshot()
        XCTAssertEqual(snapshot.taskbarCornerStyle, "rounded", "Still written, for older versions")
        target.apply(snapshot)
        XCTAssertEqual(target.taskbarMetrics, source.taskbarMetrics)
        XCTAssertEqual(target.taskbarStyle, .custom)
        XCTAssertFalse(target.taskbarShowApplicationsButton)
        XCTAssertFalse(target.taskbarHoverNames)
        XCTAssertEqual(target.snapshot(), snapshot)
        // The other styles came along too.
        target.applyStyle(.windows)
        XCTAssertEqual(target.taskbarIconSpacing, 9)
        target.applyStyle(.apple)
        XCTAssertEqual(target.taskbarMetrics, .apple(iconSize: CGFloat(target.taskbarIconPoints)))
    }

    func testAFileWithoutRememberedStylesKeepsItsLookForItsStyle() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        settings.applyStyle(.apple)
        settings.applyStyle(.windows)
        var file = SettingsSnapshot()
        file.taskbarStyle = "apple"
        file.taskbarCornerRadius = 25
        file.taskbarCornerStyle = "rounded"
        settings.apply(file)
        XCTAssertEqual(settings.taskbarStyle, .apple)
        XCTAssertEqual(settings.taskbarCornerRadius, 25)
        settings.applyStyle(.windows)
        XCTAssertEqual(settings.taskbarMetrics, .standard, "The import did not leak into Windows Taskbar")
        settings.applyStyle(.apple)
        XCTAssertEqual(settings.taskbarCornerRadius, 25)
    }

    func testAFileFromAnOlderVersionGetsItsShape() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        var old = SettingsSnapshot()
        old.taskbarCornerStyle = "rounded"
        settings.apply(old)
        XCTAssertEqual(settings.taskbarMetrics, .legacyRounded)

        old.taskbarCornerStyle = "square"
        settings.apply(old)
        XCTAssertEqual(settings.taskbarMetrics, .standard)
        XCTAssertEqual(settings.taskbarStyle, .windows)
    }

    func testValuesOutOfRangeInAFileAreBroughtIntoRange() {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        var snapshot = SettingsSnapshot()
        snapshot.taskbarIconSpacing = 500
        snapshot.taskbarEdgeGap = -20
        snapshot.taskbarLengthMode = "sideways"
        settings.apply(snapshot)
        XCTAssertEqual(settings.taskbarIconSpacing, TaskbarMetrics.iconSpacingRange.upperBound)
        XCTAssertEqual(settings.taskbarEdgeGap, 0)
        XCTAssertEqual(settings.taskbarLengthMode, .full, "A choice this version does not know is skipped")
    }

    func testAFileWithTheAppleDockStyleNeverMentionsTheDock() throws {
        let (defaults, cleanUp) = makeDefaults()
        defer { cleanUp() }
        let settings = AppSettings(defaults: defaults)
        settings.applyStyle(.apple)
        let backup = SettingsBackup(appVersion: "1.6.0 (1)", exportedAt: Date(), settings: settings.snapshot())
        let text = String(decoding: try backup.encoded(), as: UTF8.self)
        XCTAssertFalse(text.lowercased().contains("dock"), "An import must never turn another Mac's Dock off")
    }
}

final class TaskbarLookLayoutTests: XCTestCase {
    private let usable = CGRect(x: 0, y: 70, width: 1440, height: 805)

    func testStandardSpacingDrawsTheBarExactlyAsBefore() {
        for position in TaskbarPosition.allCases {
            XCTAssertEqual(
                TaskbarLayout.frame(in: usable, position: position, thickness: 44, metrics: .standard),
                TaskbarLayout.frame(in: usable, position: position, thickness: 44, floating: false)
            )
            XCTAssertEqual(
                TaskbarLayout.frame(in: usable, position: position, thickness: 44, metrics: .legacyRounded),
                TaskbarLayout.frame(in: usable, position: position, thickness: 44, floating: true)
            )
            XCTAssertEqual(
                TaskbarLayout.insets(position: position, thickness: 44, metrics: .legacyRounded),
                TaskbarLayout.insets(position: position, thickness: 44, floating: true)
            )
            for names in [true, false] {
                for namePosition in TaskbarNamePosition.allCases {
                    XCTAssertEqual(
                        TaskbarLayout.thickness(position: position, iconSize: 30, showNames: names, namePosition: namePosition, metrics: .standard),
                        TaskbarLayout.thickness(position: position, iconSize: 30, showNames: names, namePosition: namePosition)
                    )
                }
            }
        }
    }

    func testBarPaddingChangesTheThickness() {
        var metrics = TaskbarMetrics.standard
        metrics.barPadding = 12
        let thicker = TaskbarLayout.thickness(position: .bottom, iconSize: 30, showNames: false, namePosition: .right, metrics: metrics)
        let standard = TaskbarLayout.thickness(position: .bottom, iconSize: 30, showNames: false, namePosition: .right)
        XCTAssertEqual(thicker - standard, 2 * (12 - 5))
    }

    func testTheEdgeGapFloatsTheBarOffEveryEdge() {
        var metrics = TaskbarMetrics.standard
        metrics.edgeGap = 10
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .bottom, thickness: 40, metrics: metrics),
            CGRect(x: 10, y: 80, width: 1420, height: 40)
        )
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .top, thickness: 40, metrics: metrics),
            CGRect(x: 10, y: usable.maxY - 50, width: 1420, height: 40)
        )
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .left, thickness: 40, metrics: metrics),
            CGRect(x: 10, y: 80, width: 40, height: 785)
        )
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .right, thickness: 40, metrics: metrics),
            CGRect(x: 1390, y: 80, width: 40, height: 785)
        )
        // Windows keep clear of the bar, the gap, and up to 6 more points.
        XCTAssertEqual(TaskbarLayout.insets(position: .bottom, thickness: 40, metrics: metrics).bottom, 40 + 10 + 6)
        metrics.edgeGap = 2
        XCTAssertEqual(TaskbarLayout.insets(position: .left, thickness: 40, metrics: metrics).left, 40 + 2 + 2)
    }

    func testABarThatFitsItsIconsSitsWhereItIsAligned() {
        var metrics = TaskbarMetrics.standard
        metrics.lengthMode = .fit
        let expected: [TaskbarAlignment: CGFloat] = [.start: 0, .center: 520, .end: 1040]
        for (alignment, x) in expected {
            metrics.alignment = alignment
            XCTAssertEqual(
                TaskbarLayout.frame(in: usable, position: .bottom, thickness: 40, metrics: metrics, length: 400),
                CGRect(x: x, y: 70, width: 400, height: 40), "\(alignment)"
            )
        }
        // On a side bar the start is the top.
        metrics.alignment = .start
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .right, thickness: 40, metrics: metrics, length: 300),
            CGRect(x: 1400, y: usable.maxY - 300, width: 40, height: 300)
        )
        metrics.alignment = .end
        XCTAssertEqual(
            TaskbarLayout.frame(in: usable, position: .left, thickness: 40, metrics: metrics, length: 300),
            CGRect(x: 0, y: 70, width: 40, height: 300)
        )
        metrics.alignment = .center
        let centered = TaskbarLayout.frame(in: usable, position: .left, thickness: 40, metrics: metrics, length: 305)
        XCTAssertEqual(centered.midY, usable.midY, accuracy: 1)
    }

    func testABarIsNeverLongerThanItsRoom() {
        for position in TaskbarPosition.allCases {
            for alignment in TaskbarAlignment.allCases {
                for gap in [0.0, 4, 40] {
                    let metrics = TaskbarMetrics(edgeGap: gap, lengthMode: .fit, alignment: alignment)
                    let room = TaskbarLayout.frame(in: usable, position: position, thickness: 40, metrics: metrics)
                    for length in [0.0, 120.5, 5000] {
                        let bar = TaskbarLayout.frame(in: usable, position: position, thickness: 40, metrics: metrics, length: length)
                        XCTAssertTrue(room.contains(bar) || bar.isEmpty, "\(position) \(alignment) \(gap) \(length)")
                        XCTAssertLessThanOrEqual(position.isHorizontal ? bar.width : bar.height,
                                                 TaskbarLayout.roomLength(in: usable, position: position, metrics: metrics))
                    }
                }
            }
        }
    }

    func testCornersAreNeverRounderThanHalfTheBar() {
        let metrics = TaskbarMetrics(cornerRadius: 40)
        XCTAssertEqual(metrics.radius(thickness: 30), 15)
        XCTAssertEqual(TaskbarMetrics(cornerRadius: 8).radius(thickness: 30), 8)
        XCTAssertFalse(TaskbarMetrics.standard.isFloating)
        XCTAssertTrue(TaskbarMetrics.legacyRounded.isFloating)
    }

    func testTheAppleDockLookIsShortCenteredAndRounded() {
        let metrics = TaskbarMetrics.apple(iconSize: 48)
        XCTAssertEqual(metrics.lengthMode, .fit)
        XCTAssertEqual(metrics.alignment, .center)
        XCTAssertGreaterThan(metrics.edgeGap, 0)
        let thickness = TaskbarLayout.thickness(position: .bottom, iconSize: 48, showNames: false, namePosition: .right, metrics: metrics)
        XCTAssertGreaterThan(metrics.radius(thickness: thickness), 10)
        XCTAssertLessThan(metrics.radius(thickness: thickness), thickness / 2)
        for value in [metrics.iconSpacing, metrics.barPadding, metrics.endPadding, metrics.edgeGap, metrics.cornerRadius] {
            XCTAssertEqual(Double(value), Double(value).rounded(), "Presets use whole points, like the sliders")
        }
    }

    func testTheSpacingChangesHowLongTheContentIs() {
        var request = TaskbarFitRequest(
            barLength: 2000, isHorizontal: true, iconSize: 26, showNames: false, namePosition: .right,
            nameSize: 10, sectionCounts: [3, 2]
        )
        let standard = TaskbarFitting.length(request, iconSize: 26, showNames: false, visibleCount: 5, showsMore: false)
        request.metrics.iconSpacing = 10
        request.metrics.endPadding = 20
        let wider = TaskbarFitting.length(request, iconSize: 26, showNames: false, visibleCount: 5, showsMore: false)
        // Five gaps: two in the first group, one in the second, and one on each side of the line
        // between the groups. Plus both ends.
        XCTAssertEqual(wider - standard, 5 * (10 - 4) + 2 * (20 - 10))
    }

    func testTurningTheApplicationsButtonOffFreesItsRoom() {
        var request = TaskbarFitRequest(
            barLength: 2000, isHorizontal: true, iconSize: 26, showNames: false, namePosition: .right,
            nameSize: 10, sectionCounts: [4]
        )
        let with = TaskbarFitting.length(request, iconSize: 26, showNames: false, visibleCount: 4, showsMore: false)
        request.showsApplicationsButton = false
        let without = TaskbarFitting.length(request, iconSize: 26, showNames: false, visibleCount: 4, showsMore: false)
        let button = 26 + 2 * TaskbarLayout.buttonPadding
        let line = 2 * TaskbarLayout.partSpacing + TaskbarLayout.separatorThickness
        XCTAssertEqual(with - without, button + line)
    }

    func testWhatIsFittedAlwaysFitsWhateverTheSpacing() {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<400 {
            let metrics = TaskbarMetrics(
                iconSpacing: CGFloat(Int.random(in: 0...24, using: &generator)),
                barPadding: CGFloat(Int.random(in: 2...20, using: &generator)),
                endPadding: CGFloat(Int.random(in: 4...40, using: &generator))
            )
            let horizontal = Bool.random(using: &generator)
            let request = TaskbarFitRequest(
                barLength: CGFloat(Int.random(in: 200...2500, using: &generator)),
                isHorizontal: horizontal,
                iconSize: CGFloat(Int.random(in: 16...72, using: &generator)),
                showNames: Bool.random(using: &generator),
                namePosition: TaskbarNamePosition.allCases.randomElement(using: &generator)!,
                nameSize: 10,
                sectionCounts: (0..<Int.random(in: 1...4, using: &generator)).map { _ in Int.random(in: 0...15, using: &generator) },
                showsHiddenButton: Bool.random(using: &generator),
                showsTrash: Bool.random(using: &generator),
                showsApplicationsButton: Bool.random(using: &generator),
                metrics: metrics
            )
            let fit = TaskbarFitting.fit(request)
            let total = request.sectionCounts.reduce(0, +)
            let length = TaskbarFitting.length(
                request, iconSize: fit.iconSize, showNames: fit.showNames, visibleCount: fit.visibleCount,
                showsMore: fit.visibleCount < total
            )
            // With nothing left but the More button there may still be no room; otherwise it fits.
            if fit.visibleCount > 0 || total == 0 {
                XCTAssertLessThanOrEqual(length, request.barLength, "\(request)")
            }
        }
    }
}

final class TaskbarHoverLabelTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

    func testTheNameSitsBesideTheBarFacingTheScreen() {
        let size = CGSize(width: 80, height: 24)
        let icon = CGRect(x: 600, y: 4, width: 40, height: 40)
        let bottomBar = CGRect(x: 0, y: 0, width: 1440, height: 48)
        let below = TaskbarLayout.hoverLabelFrame(size: size, anchor: icon, bar: bottomBar, screen: screen, position: .bottom)
        XCTAssertEqual(below, CGRect(x: 580, y: 48 + TaskbarLayout.hoverLabelGap, width: 80, height: 24))

        let topBar = CGRect(x: 0, y: 852, width: 1440, height: 48)
        let above = TaskbarLayout.hoverLabelFrame(size: size, anchor: icon, bar: topBar, screen: screen, position: .top)
        XCTAssertEqual(above.maxY, 852 - TaskbarLayout.hoverLabelGap)

        let sideIcon = CGRect(x: 4, y: 400, width: 40, height: 40)
        let leftBar = CGRect(x: 0, y: 0, width: 48, height: 900)
        let right = TaskbarLayout.hoverLabelFrame(size: size, anchor: sideIcon, bar: leftBar, screen: screen, position: .left)
        XCTAssertEqual(right.minX, 48 + TaskbarLayout.hoverLabelGap)
        XCTAssertEqual(right.midY, sideIcon.midY)

        let rightBar = CGRect(x: 1392, y: 0, width: 48, height: 900)
        let left = TaskbarLayout.hoverLabelFrame(size: size, anchor: sideIcon, bar: rightBar, screen: screen, position: .right)
        XCTAssertEqual(left.maxX, 1392 - TaskbarLayout.hoverLabelGap)
    }

    func testTheNameNeverLeavesTheScreen() {
        let size = CGSize(width: 200, height: 24)
        let bar = CGRect(x: 0, y: 0, width: 1440, height: 48)
        let atLeft = TaskbarLayout.hoverLabelFrame(size: size, anchor: CGRect(x: 0, y: 4, width: 40, height: 40), bar: bar, screen: screen, position: .bottom)
        XCTAssertGreaterThanOrEqual(atLeft.minX, screen.minX)
        let atRight = TaskbarLayout.hoverLabelFrame(size: size, anchor: CGRect(x: 1400, y: 4, width: 40, height: 40), bar: bar, screen: screen, position: .bottom)
        XCTAssertLessThanOrEqual(atRight.maxX, screen.maxX)
        // On a display to the left of the main one, with negative x.
        let other = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
        let sideBar = CGRect(x: -1920, y: 0, width: 48, height: 1080)
        let low = TaskbarLayout.hoverLabelFrame(size: size, anchor: CGRect(x: -1916, y: 0, width: 40, height: 40), bar: sideBar, screen: other, position: .left)
        XCTAssertTrue(other.contains(low))
    }
}

final class DockBounceTests: XCTestCase {
    /// A row of Dock icons resting on the bottom edge, 50 points apart. Accessibility frames have y growing downward.
    private func row(_ count: Int, running: Bool = true) -> [DockBounces.Item] {
        (0..<count).map { DockBounces.Item(id: "app\($0)", frame: CGRect(x: 100 + $0 * 50, y: 925, width: 40, height: 52), isRunning: running) }
    }

    func testNoIconIsBouncingInARestingDock() {
        XCTAssertEqual(DockBounces.bouncing(row(10), dockEdge: .bottom), [])
    }

    func testAnIconOffTheRowIsBouncing() {
        var items = row(10)
        items[3].frame.origin.y -= 40
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), ["app3"])
        // Low in its bounce, but still off the row.
        items[3].frame.origin.y = 925 - 5
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), ["app3"])
        // A point or two is rounding, not a bounce.
        items[3].frame.origin.y = 925 - 2
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), [])
    }

    func testAnAppThatIsNotRunningNeverCounts() {
        var items = row(10)
        items[3].frame.origin.y -= 40
        items[3].isRunning = false
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), [])
    }

    func testMagnifiedIconsAreNotBouncing() {
        // Hover magnification grows icons upward from the bottom edge.
        var items = row(10)
        for index in 3...5 {
            items[index].frame = CGRect(x: items[index].frame.minX, y: 925 - 30, width: 70, height: 82)
        }
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), [])
    }

    func testSideDocksBounceSideways() {
        let left = (0..<6).map { DockBounces.Item(id: "a\($0)", frame: CGRect(x: 0, y: 100 + $0 * 50, width: 52, height: 40), isRunning: true) }
        var items = left
        items[2].frame.origin.x += 30
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .left), ["a2"])
        XCTAssertEqual(DockBounces.bouncing(left, dockEdge: .left), [])

        var right = (0..<6).map { DockBounces.Item(id: "b\($0)", frame: CGRect(x: 1388, y: 100 + $0 * 50, width: 52, height: 40), isRunning: true) }
        right[4].frame.origin.x -= 30
        XCTAssertEqual(DockBounces.bouncing(right, dockEdge: .right), ["b4"])
    }

    func testTwoAppsBouncingAtOnceAreBothFound() {
        var items = row(8)
        items[1].frame.origin.y -= 20
        items[6].frame.origin.y -= 35
        XCTAssertEqual(DockBounces.bouncing(items, dockEdge: .bottom), ["app1", "app6"])
    }

    func testTooFewIconsToCompareFindNothing() {
        XCTAssertEqual(DockBounces.bouncing([], dockEdge: .bottom), [])
        XCTAssertEqual(DockBounces.bouncing(Array(row(1)), dockEdge: .bottom), [])
    }
}
