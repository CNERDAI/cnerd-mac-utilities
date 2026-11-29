import CoreGraphics

/// How long a taskbar is along its edge of the screen.
enum TaskbarLengthMode: String, CaseIterable, Identifiable, Sendable {
    /// Runs the whole length of the edge, like the Windows taskbar.
    case full
    /// Only as long as what is on it, like the Dock. It grows and shrinks as apps open and quit.
    case fit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: "Full Width"
        case .fit: "Fit to Icons"
        }
    }
}

/// Where the icons sit along the bar, or where a bar that fits its icons sits along its edge.
enum TaskbarAlignment: String, CaseIterable, Identifiable, Sendable {
    /// Left on a top or bottom bar, top on a side bar.
    case start
    case center
    /// Right on a top or bottom bar, bottom on a side bar.
    case end

    var id: String { rawValue }

    /// The words to show for the bar's edge: left and right across the screen, top and bottom down it.
    func title(isHorizontal: Bool) -> String {
        switch self {
        case .start: isHorizontal ? "Left" : "Top"
        case .center: "Center"
        case .end: isHorizontal ? "Right" : "Bottom"
        }
    }
}

/// A look for the taskbar. Each style remembers its own settings (`TaskbarStyleProfile`):
/// whatever is changed while a style is chosen stays with that style, and choosing a style
/// brings its settings back.
enum TaskbarStyle: String, CaseIterable, Identifiable, Sendable {
    /// Full width, square, flush with the screen edge. How the taskbar has always looked.
    case windows
    /// Short, centered, floating, and rounded, with names on hover, like the macOS Dock.
    /// The stored value has no "dock" in it on purpose: a settings file must never mention the
    /// Dock, so an import can never touch another Mac's Dock (see `SettingsBackup`).
    case apple
    /// A third look of your own. The first time it is chosen it starts as a copy of the look in use.
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .windows: "Windows Taskbar"
        case .apple: "Apple Dock"
        case .custom: "Custom"
        }
    }
}

/// The spacing all around the taskbar, in points, and how long the bar is.
///
/// The default values are exactly the numbers the taskbar used before these were settings, so a
/// Mac that updates sees no change until a slider moves.
struct TaskbarMetrics: Equatable, Sendable {
    /// Space between two apps.
    var iconSpacing: CGFloat = 4
    /// Space between the icons and the long edges of the bar.
    var barPadding: CGFloat = 5
    /// Space before the first button and after the last one, along the bar.
    var endPadding: CGFloat = 10
    /// Gap between the bar and the edge of the screen. A bar with a gap floats.
    var edgeGap: CGFloat = 0
    /// How round the corners are. Never rounder than half the bar's thickness.
    var cornerRadius: CGFloat = 0
    var lengthMode: TaskbarLengthMode = .full
    var alignment: TaskbarAlignment = .start

    /// The Windows Taskbar look, and the look of every taskbar before version 1.6.0.
    static let standard = TaskbarMetrics()
    /// What Rounded Edges looked like in version 1.5.0 and earlier.
    static let legacyRounded = TaskbarMetrics(edgeGap: 6, cornerRadius: 14)

    static let iconSpacingRange: ClosedRange<Double> = 0...24
    static let barPaddingRange: ClosedRange<Double> = 2...20
    /// Never below 4, so a short bar always keeps a little empty bar to right-click and drag.
    static let endPaddingRange: ClosedRange<Double> = 4...40
    static let edgeGapRange: ClosedRange<Double> = 0...40
    static let cornerRadiusRange: ClosedRange<Double> = 0...40

    /// Whole points, kept inside a slider's range.
    static func clamped(_ value: Double, to range: ClosedRange<Double>) -> Double {
        guard value.isFinite else { return range.lowerBound }
        return min(max(value.rounded(), range.lowerBound), range.upperBound)
    }

    /// True when the bar stands off the screen edge.
    var isFloating: Bool { edgeGap > 0 }

    /// Room kept between a floating bar and the windows beside it. Version 1.5.0 kept 6 points.
    var windowGap: CGFloat { min(edgeGap, TaskbarLayout.floatingMargin) }

    /// The corner radius as drawn on a bar of this thickness: at most a half circle at each end.
    func radius(thickness: CGFloat) -> CGFloat {
        max(0, min(cornerRadius, thickness / 2))
    }

    /// The Apple Dock look for icons of a given size.
    ///
    /// Tuned against screenshots of the macOS 27.2 Dock beside it, at the same icon size: icons
    /// close together, a thin rim around them, a few points off the screen edge, and corners
    /// about a third of the bar's height. The buttons keep their own padding, so icons never touch.
    static func apple(iconSize: CGFloat) -> TaskbarMetrics {
        var metrics = TaskbarMetrics(
            iconSpacing: 0, barPadding: 2, endPadding: 4, edgeGap: 4, cornerRadius: 0,
            lengthMode: .fit, alignment: .center
        )
        let thickness = iconSize + 2 * (TaskbarLayout.buttonPadding + metrics.barPadding)
        metrics.cornerRadius = CGFloat(clamped(Double(thickness * appleCornerShare), to: cornerRadiusRange))
        return metrics
    }

    /// The Apple Dock's corner radius as a share of its height.
    static let appleCornerShare: CGFloat = 0.34
}

/// What one style remembers: the Look and Spacing settings, the Applications button, the app
/// names, and the glass. Icon size, position, and the apps themselves belong to no style.
///
/// Choices are stored as plain text, so a file with a choice this version does not know still
/// reads (see `SettingsSnapshot`). None of the names mention the Dock.
struct TaskbarStyleProfile: Codable, Equatable, Sendable {
    var iconSpacing: Double
    var barPadding: Double
    var endPadding: Double
    var edgeGap: Double
    var cornerRadius: Double
    var lengthMode: String
    var alignment: String
    var showApplicationsButton: Bool
    var showAppNames: Bool
    var glassBackground: Bool

    init(metrics: TaskbarMetrics, showApplicationsButton: Bool, showAppNames: Bool, glassBackground: Bool) {
        iconSpacing = Double(metrics.iconSpacing)
        barPadding = Double(metrics.barPadding)
        endPadding = Double(metrics.endPadding)
        edgeGap = Double(metrics.edgeGap)
        cornerRadius = Double(metrics.cornerRadius)
        lengthMode = metrics.lengthMode.rawValue
        alignment = metrics.alignment.rawValue
        self.showApplicationsButton = showApplicationsButton
        self.showAppNames = showAppNames
        self.glassBackground = glassBackground
    }

    /// The spacing, kept inside the sliders' ranges. A choice this version does not know falls
    /// back to the standard one.
    var metrics: TaskbarMetrics {
        TaskbarMetrics(
            iconSpacing: CGFloat(TaskbarMetrics.clamped(iconSpacing, to: TaskbarMetrics.iconSpacingRange)),
            barPadding: CGFloat(TaskbarMetrics.clamped(barPadding, to: TaskbarMetrics.barPaddingRange)),
            endPadding: CGFloat(TaskbarMetrics.clamped(endPadding, to: TaskbarMetrics.endPaddingRange)),
            edgeGap: CGFloat(TaskbarMetrics.clamped(edgeGap, to: TaskbarMetrics.edgeGapRange)),
            cornerRadius: CGFloat(TaskbarMetrics.clamped(cornerRadius, to: TaskbarMetrics.cornerRadiusRange)),
            lengthMode: TaskbarLengthMode(rawValue: lengthMode) ?? .full,
            alignment: TaskbarAlignment(rawValue: alignment) ?? .start
        )
    }

    /// The same profile with its values inside the sliders' ranges.
    var clamped: TaskbarStyleProfile {
        TaskbarStyleProfile(
            metrics: metrics, showApplicationsButton: showApplicationsButton,
            showAppNames: showAppNames, glassBackground: glassBackground
        )
    }

    /// What a style starts as, and what Reset puts back. Custom starts from the Windows numbers
    /// when reset; the first time it is chosen it copies the look in use instead.
    static func original(for style: TaskbarStyle, iconSize: CGFloat) -> TaskbarStyleProfile {
        switch style {
        case .windows, .custom:
            TaskbarStyleProfile(metrics: .standard, showApplicationsButton: true, showAppNames: true, glassBackground: true)
        case .apple:
            TaskbarStyleProfile(metrics: .apple(iconSize: iconSize), showApplicationsButton: false, showAppNames: false, glassBackground: true)
        }
    }
}
