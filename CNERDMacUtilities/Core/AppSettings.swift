import Foundation
import Observation

/// All persistent preferences, stored in UserDefaults.
/// Views bind to these properties. Controllers react to `.appSettingsDidChange`.
@MainActor
@Observable
final class AppSettings {
    enum Key: String, CaseIterable {
        case windowManagerEnabled = "windowManager.enabled"
        case maximizeEnabled = "windowManager.maximizeEnabled"
        case greenButtonEnabled = "windowManager.greenButtonEnabled"
        case snappingEnabled = "windowManager.snappingEnabled"
        case windowShortcutsEnabled = "windowManager.shortcutsEnabled"
        case shortcuts = "windowManager.shortcuts"
        case finderEnabled = "finder.enabled"
        case finderQuickFolders = "finder.quickFolders"
        case desktopEnabled = "desktop.enabled"
        case desktopSortOrder = "desktop.sortOrder"
        case showMenuBarIcon = "general.showMenuBarIcon"
        case hasDonated = "general.hasDonated"
        case taskbarEnabled = "taskbar.enabled"
        case taskbarDisplayMode = "taskbar.displayMode"
        case taskbarAppScope = "taskbar.appScope"
        case taskbarShowAppNames = "taskbar.showAppNames"
        case taskbarReserveSpace = "taskbar.reserveSpace"
        case taskbarPosition = "taskbar.position"
        /// Version 1.0 icon size: "small", "medium", or "large". Only read, to carry the choice over.
        case taskbarIconSize = "taskbar.iconSize"
        case taskbarIconPoints = "taskbar.iconPoints"
        case taskbarNamePosition = "taskbar.namePosition"
        case taskbarGlassBackground = "taskbar.glassBackground"
        /// Version 1.5.0 shape: "square" or "rounded". Read once to carry the choice over, and
        /// still written so an older version reads a close match.
        case taskbarCornerStyle = "taskbar.cornerStyle"
        case taskbarStyle = "taskbar.style"
        case taskbarLengthMode = "taskbar.lengthMode"
        case taskbarAlignment = "taskbar.alignment"
        case taskbarIconSpacing = "taskbar.iconSpacing"
        case taskbarBarPadding = "taskbar.barPadding"
        case taskbarEndPadding = "taskbar.endPadding"
        case taskbarEdgeGap = "taskbar.edgeGap"
        case taskbarCornerRadius = "taskbar.cornerRadius"
        case taskbarShowApplicationsButton = "taskbar.showApplicationsButton"
        case taskbarHoverNames = "taskbar.hoverNames"
        case taskbarNameSize = "taskbar.nameSize"
        case taskbarShowTrash = "taskbar.showTrash"
        case taskbarBounceIcons = "taskbar.bounceIcons"
        case taskbarShowBadges = "taskbar.showBadges"
        case taskbarPinnedApps = "taskbar.pinnedApps"
        case taskbarAppOrder = "taskbar.appOrder"
        case taskbarGroupingEnabled = "taskbar.groupingEnabled"
        case taskbarAutoGroupNewApps = "taskbar.autoGroupNewApps"
        case taskbarGroups = "taskbar.groups"
        case taskbarHiddenApps = "taskbar.hiddenApps"
        case taskbarHiddenIcon = "taskbar.hiddenIcon"
        case taskbarDisplayRules = "taskbar.displayRules"
        case taskbarTurnsDockOff = "taskbar.turnsDockOff"
        case dockAutoHideBeforeOff = "dock.autoHideBeforeOff"
        case dockOffAgainAtLaunch = "dock.offAgainAtLaunch"
    }

    // Window Manager
    var windowManagerEnabled: Bool { didSet { store(windowManagerEnabled, .windowManagerEnabled) } }
    var maximizeEnabled: Bool { didSet { store(maximizeEnabled, .maximizeEnabled) } }
    var greenButtonEnabled: Bool { didSet { store(greenButtonEnabled, .greenButtonEnabled) } }
    var snappingEnabled: Bool { didSet { store(snappingEnabled, .snappingEnabled) } }
    var windowShortcutsEnabled: Bool { didSet { store(windowShortcutsEnabled, .windowShortcutsEnabled) } }
    /// Keyboard shortcuts by action. A missing action means "no shortcut".
    var shortcuts: [ShortcutAction: KeyCombo] { didSet { storeShortcuts() } }

    // Finder Enhancements
    var finderEnabled: Bool { didSet { store(finderEnabled, .finderEnabled) } }
    /// Folders the person added to the quick folders, in order. Paths inside the home folder
    /// start with "~". See `QuickFolders`.
    var finderQuickFolders: [String] { didSet { store(finderQuickFolders, .finderQuickFolders) } }

    // Desktop Manager
    var desktopEnabled: Bool { didSet { store(desktopEnabled, .desktopEnabled) } }
    var desktopSortOrder: DesktopSortOrder { didSet { store(desktopSortOrder.rawValue, .desktopSortOrder) } }

    // Taskbar
    var taskbarEnabled: Bool { didSet { store(taskbarEnabled, .taskbarEnabled) } }
    var taskbarDisplayMode: TaskbarDisplayMode { didSet { store(taskbarDisplayMode.rawValue, .taskbarDisplayMode) } }
    /// Which taskbars an app shows on when more than one display has a taskbar.
    var taskbarAppScope: TaskbarAppScope { didSet { store(taskbarAppScope.rawValue, .taskbarAppScope) } }
    var taskbarShowAppNames: Bool { didSet { store(taskbarShowAppNames, .taskbarShowAppNames) } }
    /// Which edge of each display the taskbar uses. Independent of the macOS Dock.
    var taskbarPosition: TaskbarPosition { didSet { store(taskbarPosition.rawValue, .taskbarPosition) } }
    /// Size of the app icons in points. See `TaskbarIconScale` for the range.
    var taskbarIconPoints: Double { didSet { store(taskbarIconPoints, .taskbarIconPoints) } }
    /// Where an app's name sits relative to its icon.
    var taskbarNamePosition: TaskbarNamePosition { didSet { store(taskbarNamePosition.rawValue, .taskbarNamePosition) } }
    /// Translucent glass look when on, solid bar when off.
    var taskbarGlassBackground: Bool { didSet { store(taskbarGlassBackground, .taskbarGlassBackground) } }
    /// The ready-made look last chosen, or Custom once a slider moved. See `applyStyle(_:)`.
    var taskbarStyle: TaskbarStyle { didSet { store(taskbarStyle.rawValue, .taskbarStyle) } }
    /// Full Width, or Fit to Icons like the Dock.
    var taskbarLengthMode: TaskbarLengthMode { didSet { store(taskbarLengthMode.rawValue, .taskbarLengthMode) } }
    /// Where the icons sit along the bar, or where a bar that fits its icons sits along its edge.
    var taskbarAlignment: TaskbarAlignment { didSet { store(taskbarAlignment.rawValue, .taskbarAlignment) } }
    /// Space between two apps, in points. See `TaskbarMetrics` for the ranges.
    var taskbarIconSpacing: Double { didSet { store(taskbarIconSpacing, .taskbarIconSpacing) } }
    /// Space between the icons and the long edges of the bar.
    var taskbarBarPadding: Double { didSet { store(taskbarBarPadding, .taskbarBarPadding) } }
    /// Space before the first button and after the last one.
    var taskbarEndPadding: Double { didSet { store(taskbarEndPadding, .taskbarEndPadding) } }
    /// Gap between the bar and the edge of the screen.
    var taskbarEdgeGap: Double { didSet { storeShape(taskbarEdgeGap, .taskbarEdgeGap) } }
    /// How round the bar's corners are.
    var taskbarCornerRadius: Double { didSet { storeShape(taskbarCornerRadius, .taskbarCornerRadius) } }
    /// The Applications button at the start of the taskbar.
    var taskbarShowApplicationsButton: Bool { didSet { store(taskbarShowApplicationsButton, .taskbarShowApplicationsButton) } }
    /// When on, an app's name shows beside the taskbar while the pointer is on its icon, unless
    /// the name is already drawn on the bar.
    var taskbarHoverNames: Bool { didSet { store(taskbarHoverNames, .taskbarHoverNames) } }
    var taskbarNameSize: TaskbarNameSize { didSet { store(taskbarNameSize.rawValue, .taskbarNameSize) } }
    var taskbarShowTrash: Bool { didSet { store(taskbarShowTrash, .taskbarShowTrash) } }
    /// When on, an app's icon bounces while the app opens and when the app has something new.
    var taskbarBounceIcons: Bool { didSet { store(taskbarBounceIcons, .taskbarBounceIcons) } }
    /// When on, the taskbar shows the badges the Dock shows, such as the unread count on Mail.
    var taskbarShowBadges: Bool { didSet { store(taskbarShowBadges, .taskbarShowBadges) } }
    /// Bundle identifiers of apps kept on the taskbar even when they are not running.
    var taskbarPinnedApps: [String] { didSet { store(taskbarPinnedApps, .taskbarPinnedApps) } }
    /// Bundle identifiers in the order the user arranged them. Apps keep their spot between launches.
    var taskbarAppOrder: [String] { didSet { store(taskbarAppOrder, .taskbarAppOrder) } }
    /// When on, the taskbar shows apps in groups with a divider between them.
    var taskbarGroupingEnabled: Bool { didSet { store(taskbarGroupingEnabled, .taskbarGroupingEnabled) } }
    /// When on, an app seen for the first time goes into the group for its topic. When off, it goes into Other.
    var taskbarAutoGroupNewApps: Bool { didSet { store(taskbarAutoGroupNewApps, .taskbarAutoGroupNewApps) } }
    /// The groups, in the order they show. Only used while grouping is on.
    var taskbarGroups: [TaskbarGroup] { didSet { storeGroups() } }
    /// Bundle identifiers of apps tucked behind the Hidden Apps button, in the order the pop-up shows them.
    var taskbarHiddenApps: [String] { didSet { store(taskbarHiddenApps, .taskbarHiddenApps) } }
    var taskbarHiddenIcon: HiddenAppsIcon { didSet { store(taskbarHiddenIcon.rawValue, .taskbarHiddenIcon) } }
    /// What each display's taskbar shows when it was set up by hand. Displays not listed follow `taskbarAppScope`.
    var taskbarDisplayRules: [TaskbarDisplayRule] { didSet { storeDisplayRules() } }
    /// True when the Dock was turned off the last time the taskbar was in use.
    /// Switching back to the taskbar then turns the Dock off again.
    var taskbarTurnsDockOff: Bool { didSet { store(taskbarTurnsDockOff, .taskbarTurnsDockOff) } }
    /// What the Dock's auto-hide setting was before the Dock was turned off, so it can be put back.
    var dockAutoHideBeforeOff: Bool { didSet { store(dockAutoHideBeforeOff, .dockAutoHideBeforeOff) } }
    /// True when the Dock was off as the app quit. The app brings the Dock back on the way out
    /// and turns it off again at the next launch.
    var dockOffAgainAtLaunch: Bool { didSet { store(dockOffAgainAtLaunch, .dockOffAgainAtLaunch) } }
    /// When on, Window Manager keeps maximized and snapped windows clear of the taskbar.
    var taskbarReserveSpace: Bool { didSet { store(taskbarReserveSpace, .taskbarReserveSpace) } }

    // General
    var showMenuBarIcon: Bool { didSet { store(showMenuBarIcon, .showMenuBarIcon) } }
    /// Turned on by the person to say they have donated. Honor system: nothing checks it and
    /// nothing is sent. It only swaps the Donate button for a thank-you.
    var hasDonated: Bool { didSet { store(hasDonated, .hasDonated) } }

    private let defaults: UserDefaults
    /// True while many settings change together. See `batch`.
    @ObservationIgnored private var isBatching = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Before the defaults are registered, so the shape read is one an older version saved.
        Self.carryOverCornerStyle(in: defaults)
        defaults.register(defaults: [
            Key.windowManagerEnabled.rawValue: true,
            Key.maximizeEnabled.rawValue: true,
            Key.greenButtonEnabled.rawValue: false,
            Key.snappingEnabled.rawValue: true,
            Key.windowShortcutsEnabled.rawValue: true,
            Key.finderEnabled.rawValue: true,
            Key.desktopEnabled.rawValue: true,
            Key.desktopSortOrder.rawValue: DesktopSortOrder.name.rawValue,
            Key.showMenuBarIcon.rawValue: true,
            Key.taskbarEnabled.rawValue: false,
            Key.taskbarDisplayMode.rawValue: TaskbarDisplayMode.allDisplays.rawValue,
            Key.taskbarAppScope.rawValue: TaskbarAppScope.allTaskbars.rawValue,
            Key.taskbarShowAppNames.rawValue: true,
            Key.taskbarReserveSpace.rawValue: true,
            Key.taskbarPosition.rawValue: TaskbarPosition.bottom.rawValue,
            Key.taskbarNamePosition.rawValue: TaskbarNamePosition.right.rawValue,
            Key.taskbarGlassBackground.rawValue: true,
            Key.taskbarCornerStyle.rawValue: TaskbarCornerStyle.square.rawValue,
            Key.taskbarNameSize.rawValue: TaskbarNameSize.small.rawValue,
            Key.taskbarShowTrash.rawValue: true,
            Key.taskbarBounceIcons.rawValue: true,
            Key.taskbarShowBadges.rawValue: true,
            Key.taskbarLengthMode.rawValue: TaskbarLengthMode.full.rawValue,
            Key.taskbarAlignment.rawValue: TaskbarAlignment.start.rawValue,
            Key.taskbarIconSpacing.rawValue: Double(TaskbarMetrics.standard.iconSpacing),
            Key.taskbarBarPadding.rawValue: Double(TaskbarMetrics.standard.barPadding),
            Key.taskbarEndPadding.rawValue: Double(TaskbarMetrics.standard.endPadding),
            Key.taskbarEdgeGap.rawValue: Double(TaskbarMetrics.standard.edgeGap),
            Key.taskbarCornerRadius.rawValue: Double(TaskbarMetrics.standard.cornerRadius),
            Key.taskbarShowApplicationsButton.rawValue: true,
            Key.taskbarHoverNames.rawValue: true,
            Key.taskbarGroupingEnabled.rawValue: false,
            Key.taskbarAutoGroupNewApps.rawValue: true,
        ])

        windowManagerEnabled = defaults.bool(forKey: Key.windowManagerEnabled.rawValue)
        maximizeEnabled = defaults.bool(forKey: Key.maximizeEnabled.rawValue)
        greenButtonEnabled = defaults.bool(forKey: Key.greenButtonEnabled.rawValue)
        snappingEnabled = defaults.bool(forKey: Key.snappingEnabled.rawValue)
        windowShortcutsEnabled = defaults.bool(forKey: Key.windowShortcutsEnabled.rawValue)
        shortcuts = Self.loadShortcuts(from: defaults)
        finderEnabled = defaults.bool(forKey: Key.finderEnabled.rawValue)
        finderQuickFolders = defaults.stringArray(forKey: Key.finderQuickFolders.rawValue) ?? []
        desktopEnabled = defaults.bool(forKey: Key.desktopEnabled.rawValue)
        desktopSortOrder = DesktopSortOrder(rawValue: defaults.string(forKey: Key.desktopSortOrder.rawValue) ?? "") ?? .name
        taskbarEnabled = defaults.bool(forKey: Key.taskbarEnabled.rawValue)
        taskbarDisplayMode = TaskbarDisplayMode(rawValue: defaults.string(forKey: Key.taskbarDisplayMode.rawValue) ?? "") ?? .allDisplays
        taskbarAppScope = TaskbarAppScope(rawValue: defaults.string(forKey: Key.taskbarAppScope.rawValue) ?? "") ?? .allTaskbars
        taskbarShowAppNames = defaults.bool(forKey: Key.taskbarShowAppNames.rawValue)
        taskbarReserveSpace = defaults.bool(forKey: Key.taskbarReserveSpace.rawValue)
        taskbarPosition = TaskbarPosition(rawValue: defaults.string(forKey: Key.taskbarPosition.rawValue) ?? "") ?? .bottom
        taskbarIconPoints = TaskbarIconScale.clamped(
            (defaults.object(forKey: Key.taskbarIconPoints.rawValue) as? Double)
                ?? TaskbarIconScale.points(forLegacySize: defaults.string(forKey: Key.taskbarIconSize.rawValue))
        )
        taskbarNamePosition = TaskbarNamePosition(rawValue: defaults.string(forKey: Key.taskbarNamePosition.rawValue) ?? "") ?? .right
        taskbarGlassBackground = defaults.bool(forKey: Key.taskbarGlassBackground.rawValue)
        taskbarStyle = TaskbarStyle(rawValue: defaults.string(forKey: Key.taskbarStyle.rawValue) ?? "") ?? .windows
        taskbarLengthMode = TaskbarLengthMode(rawValue: defaults.string(forKey: Key.taskbarLengthMode.rawValue) ?? "") ?? .full
        taskbarAlignment = TaskbarAlignment(rawValue: defaults.string(forKey: Key.taskbarAlignment.rawValue) ?? "") ?? .start
        taskbarIconSpacing = TaskbarMetrics.clamped(defaults.double(forKey: Key.taskbarIconSpacing.rawValue), to: TaskbarMetrics.iconSpacingRange)
        taskbarBarPadding = TaskbarMetrics.clamped(defaults.double(forKey: Key.taskbarBarPadding.rawValue), to: TaskbarMetrics.barPaddingRange)
        taskbarEndPadding = TaskbarMetrics.clamped(defaults.double(forKey: Key.taskbarEndPadding.rawValue), to: TaskbarMetrics.endPaddingRange)
        taskbarEdgeGap = TaskbarMetrics.clamped(defaults.double(forKey: Key.taskbarEdgeGap.rawValue), to: TaskbarMetrics.edgeGapRange)
        taskbarCornerRadius = TaskbarMetrics.clamped(defaults.double(forKey: Key.taskbarCornerRadius.rawValue), to: TaskbarMetrics.cornerRadiusRange)
        taskbarShowApplicationsButton = defaults.bool(forKey: Key.taskbarShowApplicationsButton.rawValue)
        taskbarHoverNames = defaults.bool(forKey: Key.taskbarHoverNames.rawValue)
        taskbarNameSize = TaskbarNameSize(rawValue: defaults.string(forKey: Key.taskbarNameSize.rawValue) ?? "") ?? .small
        taskbarShowTrash = defaults.bool(forKey: Key.taskbarShowTrash.rawValue)
        taskbarBounceIcons = defaults.bool(forKey: Key.taskbarBounceIcons.rawValue)
        taskbarShowBadges = defaults.bool(forKey: Key.taskbarShowBadges.rawValue)
        taskbarPinnedApps = defaults.stringArray(forKey: Key.taskbarPinnedApps.rawValue) ?? []
        taskbarAppOrder = defaults.stringArray(forKey: Key.taskbarAppOrder.rawValue) ?? []
        taskbarGroupingEnabled = defaults.bool(forKey: Key.taskbarGroupingEnabled.rawValue)
        taskbarAutoGroupNewApps = defaults.bool(forKey: Key.taskbarAutoGroupNewApps.rawValue)
        taskbarGroups = Self.loadGroups(from: defaults)
        taskbarHiddenApps = defaults.stringArray(forKey: Key.taskbarHiddenApps.rawValue) ?? []
        taskbarHiddenIcon = HiddenAppsIcon(rawValue: defaults.string(forKey: Key.taskbarHiddenIcon.rawValue) ?? "") ?? .sunglasses
        taskbarDisplayRules = Self.loadDisplayRules(from: defaults)
        taskbarTurnsDockOff = defaults.bool(forKey: Key.taskbarTurnsDockOff.rawValue)
        dockAutoHideBeforeOff = defaults.bool(forKey: Key.dockAutoHideBeforeOff.rawValue)
        dockOffAgainAtLaunch = defaults.bool(forKey: Key.dockOffAgainAtLaunch.rawValue)
        showMenuBarIcon = defaults.bool(forKey: Key.showMenuBarIcon.rawValue)
        hasDonated = defaults.bool(forKey: Key.hasDonated.rawValue)
    }

    /// Puts every shortcut back to its default.
    func resetShortcuts() {
        shortcuts = ShortcutAction.defaultShortcuts
    }

    // MARK: - Taskbar look

    /// The spacing and length of the taskbar, as the layout uses them.
    var taskbarMetrics: TaskbarMetrics {
        TaskbarMetrics(
            iconSpacing: CGFloat(taskbarIconSpacing),
            barPadding: CGFloat(taskbarBarPadding),
            endPadding: CGFloat(taskbarEndPadding),
            edgeGap: CGFloat(taskbarEdgeGap),
            cornerRadius: CGFloat(taskbarCornerRadius),
            lengthMode: taskbarLengthMode,
            alignment: taskbarAlignment
        )
    }

    /// The version 1.5.0 shape: Rounded for a bar with rounded corners or a gap to the screen
    /// edge, Square otherwise. Setting it puts back exactly the look that version had.
    var taskbarCornerStyle: TaskbarCornerStyle {
        get { taskbarCornerRadius > 0 || taskbarEdgeGap > 0 ? .rounded : .square }
        set { batch { applyCornerStyle(newValue) } }
    }

    /// Sets the sliders and switches of a ready-made look. Icon size, position, and the apps
    /// themselves are left alone. Custom keeps everything as it is.
    func applyStyle(_ style: TaskbarStyle) {
        batch {
            switch style {
            case .windows:
                setMetrics(.standard)
                taskbarShowApplicationsButton = true
            case .apple:
                setMetrics(.apple(iconSize: CGFloat(taskbarIconPoints)))
                taskbarShowApplicationsButton = false
                taskbarShowAppNames = false
                taskbarHoverNames = true
                taskbarGlassBackground = true
            case .custom:
                break
            }
            taskbarStyle = style
        }
    }

    /// Puts the spacing back to the Windows Taskbar numbers and leaves the switches alone.
    func resetTaskbarSpacing() {
        batch {
            setMetrics(.standard)
            taskbarStyle = matchesWindowsLook ? .windows : .custom
        }
    }

    /// Called when a slider or a picker of the look changes by hand.
    func markTaskbarStyleCustom() {
        if taskbarStyle != .custom { taskbarStyle = .custom }
    }

    private var matchesWindowsLook: Bool {
        taskbarMetrics == .standard && taskbarShowApplicationsButton
    }

    private func setMetrics(_ metrics: TaskbarMetrics) {
        taskbarIconSpacing = Double(metrics.iconSpacing)
        taskbarBarPadding = Double(metrics.barPadding)
        taskbarEndPadding = Double(metrics.endPadding)
        taskbarEdgeGap = Double(metrics.edgeGap)
        taskbarCornerRadius = Double(metrics.cornerRadius)
        taskbarLengthMode = metrics.lengthMode
        taskbarAlignment = metrics.alignment
    }

    /// The look a version 1.5.0 shape stands for. Only the gap and the corners change.
    private func applyCornerStyle(_ style: TaskbarCornerStyle) {
        let shape: TaskbarMetrics = style == .rounded ? .legacyRounded : .standard
        taskbarEdgeGap = Double(shape.edgeGap)
        taskbarCornerRadius = Double(shape.cornerRadius)
        taskbarStyle = matchesWindowsLook ? .windows : .custom
    }

    /// The first time version 1.6.0 or later runs, the shape chosen in an older version becomes
    /// the matching slider values, so the taskbar looks exactly as it did. Runs once.
    static func carryOverCornerStyle(in defaults: UserDefaults) {
        guard defaults.object(forKey: Key.taskbarStyle.rawValue) == nil else { return }
        let wasRounded = defaults.string(forKey: Key.taskbarCornerStyle.rawValue) == TaskbarCornerStyle.rounded.rawValue
        // The style is saved here, before any slider can be, so with no style saved yet no
        // slider was saved either. Their values can be set without looking.
        if wasRounded {
            let shape = TaskbarMetrics.legacyRounded
            defaults.set(Double(shape.edgeGap), forKey: Key.taskbarEdgeGap.rawValue)
            defaults.set(Double(shape.cornerRadius), forKey: Key.taskbarCornerRadius.rawValue)
        }
        let style: TaskbarStyle = wasRounded ? .custom : .windows
        defaults.set(style.rawValue, forKey: Key.taskbarStyle.rawValue)
    }

    // MARK: - Export and import

    /// Everything that can move to another Mac. Left out: the Dock on or off state, which
    /// belongs to this Mac, and app identifiers that only last until the app quits ("pid:123").
    func snapshot() -> SettingsSnapshot {
        func lasting(_ ids: [String]) -> [String] { ids.filter { !$0.hasPrefix("pid:") } }
        return SettingsSnapshot(
            windowManagerEnabled: windowManagerEnabled,
            maximizeEnabled: maximizeEnabled,
            greenButtonEnabled: greenButtonEnabled,
            snappingEnabled: snappingEnabled,
            windowShortcutsEnabled: windowShortcutsEnabled,
            shortcuts: Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) }),
            finderEnabled: finderEnabled,
            finderQuickFolders: finderQuickFolders,
            desktopEnabled: desktopEnabled,
            desktopSortOrder: desktopSortOrder.rawValue,
            taskbarEnabled: taskbarEnabled,
            taskbarDisplayMode: taskbarDisplayMode.rawValue,
            taskbarAppScope: taskbarAppScope.rawValue,
            taskbarShowAppNames: taskbarShowAppNames,
            taskbarReserveSpace: taskbarReserveSpace,
            taskbarPosition: taskbarPosition.rawValue,
            taskbarIconPoints: taskbarIconPoints,
            taskbarNamePosition: taskbarNamePosition.rawValue,
            taskbarGlassBackground: taskbarGlassBackground,
            taskbarCornerStyle: taskbarCornerStyle.rawValue,
            taskbarStyle: taskbarStyle.rawValue,
            taskbarLengthMode: taskbarLengthMode.rawValue,
            taskbarAlignment: taskbarAlignment.rawValue,
            taskbarIconSpacing: taskbarIconSpacing,
            taskbarBarPadding: taskbarBarPadding,
            taskbarEndPadding: taskbarEndPadding,
            taskbarEdgeGap: taskbarEdgeGap,
            taskbarCornerRadius: taskbarCornerRadius,
            taskbarShowApplicationsButton: taskbarShowApplicationsButton,
            taskbarHoverNames: taskbarHoverNames,
            taskbarNameSize: taskbarNameSize.rawValue,
            taskbarShowTrash: taskbarShowTrash,
            taskbarBounceIcons: taskbarBounceIcons,
            taskbarShowBadges: taskbarShowBadges,
            taskbarPinnedApps: lasting(taskbarPinnedApps),
            taskbarAppOrder: lasting(taskbarAppOrder),
            taskbarGroupingEnabled: taskbarGroupingEnabled,
            taskbarAutoGroupNewApps: taskbarAutoGroupNewApps,
            taskbarGroups: taskbarGroups.map { TaskbarGroup(id: $0.id, name: $0.name, appIDs: lasting($0.appIDs)) },
            taskbarHiddenApps: lasting(taskbarHiddenApps),
            taskbarHiddenIcon: taskbarHiddenIcon.rawValue,
            taskbarDisplayRules: taskbarDisplayRules,
            showMenuBarIcon: showMenuBarIcon,
            hasDonated: hasDonated
        )
    }

    /// Takes over every setting the snapshot has. A setting the snapshot does not have, or has
    /// with a value this version does not know, stays as it is. The rest of the app hears about
    /// it once, at the end, so nothing reacts to a half-applied setup.
    func apply(_ snapshot: SettingsSnapshot) {
        batch {
            if let value = snapshot.windowManagerEnabled { windowManagerEnabled = value }
            if let value = snapshot.maximizeEnabled { maximizeEnabled = value }
            if let value = snapshot.greenButtonEnabled { greenButtonEnabled = value }
            if let value = snapshot.snappingEnabled { snappingEnabled = value }
            if let value = snapshot.windowShortcutsEnabled { windowShortcutsEnabled = value }
            if let saved = snapshot.shortcuts {
                var result: [ShortcutAction: KeyCombo] = [:]
                for (rawAction, combo) in saved {
                    if let action = ShortcutAction(rawValue: rawAction) { result[action] = combo }
                }
                shortcuts = result
            }
            if let value = snapshot.finderEnabled { finderEnabled = value }
            if let value = snapshot.finderQuickFolders { finderQuickFolders = value }
            if let value = snapshot.desktopEnabled { desktopEnabled = value }
            if let value = snapshot.desktopSortOrder.flatMap(DesktopSortOrder.init(rawValue:)) { desktopSortOrder = value }

            if let value = snapshot.taskbarDisplayMode.flatMap(TaskbarDisplayMode.init(rawValue:)) { taskbarDisplayMode = value }
            if let value = snapshot.taskbarAppScope.flatMap(TaskbarAppScope.init(rawValue:)) { taskbarAppScope = value }
            if let value = snapshot.taskbarShowAppNames { taskbarShowAppNames = value }
            if let value = snapshot.taskbarReserveSpace { taskbarReserveSpace = value }
            if let value = snapshot.taskbarPosition.flatMap(TaskbarPosition.init(rawValue:)) { taskbarPosition = value }
            if let value = snapshot.taskbarIconPoints { taskbarIconPoints = TaskbarIconScale.clamped(value) }
            if let value = snapshot.taskbarNamePosition.flatMap(TaskbarNamePosition.init(rawValue:)) { taskbarNamePosition = value }
            if let value = snapshot.taskbarGlassBackground { taskbarGlassBackground = value }
            // A file from version 1.5.0 or earlier only has the shape. A newer file also has the
            // sliders, which then win.
            if let value = snapshot.taskbarCornerStyle.flatMap(TaskbarCornerStyle.init(rawValue:)) { applyCornerStyle(value) }
            if let value = snapshot.taskbarLengthMode.flatMap(TaskbarLengthMode.init(rawValue:)) { taskbarLengthMode = value }
            if let value = snapshot.taskbarAlignment.flatMap(TaskbarAlignment.init(rawValue:)) { taskbarAlignment = value }
            if let value = snapshot.taskbarIconSpacing { taskbarIconSpacing = TaskbarMetrics.clamped(value, to: TaskbarMetrics.iconSpacingRange) }
            if let value = snapshot.taskbarBarPadding { taskbarBarPadding = TaskbarMetrics.clamped(value, to: TaskbarMetrics.barPaddingRange) }
            if let value = snapshot.taskbarEndPadding { taskbarEndPadding = TaskbarMetrics.clamped(value, to: TaskbarMetrics.endPaddingRange) }
            if let value = snapshot.taskbarEdgeGap { taskbarEdgeGap = TaskbarMetrics.clamped(value, to: TaskbarMetrics.edgeGapRange) }
            if let value = snapshot.taskbarCornerRadius { taskbarCornerRadius = TaskbarMetrics.clamped(value, to: TaskbarMetrics.cornerRadiusRange) }
            if let value = snapshot.taskbarShowApplicationsButton { taskbarShowApplicationsButton = value }
            if let value = snapshot.taskbarHoverNames { taskbarHoverNames = value }
            if let value = snapshot.taskbarStyle.flatMap(TaskbarStyle.init(rawValue:)) { taskbarStyle = value }
            if let value = snapshot.taskbarNameSize.flatMap(TaskbarNameSize.init(rawValue:)) { taskbarNameSize = value }
            if let value = snapshot.taskbarShowTrash { taskbarShowTrash = value }
            if let value = snapshot.taskbarBounceIcons { taskbarBounceIcons = value }
            if let value = snapshot.taskbarShowBadges { taskbarShowBadges = value }
            if let value = snapshot.taskbarPinnedApps { taskbarPinnedApps = value }
            if let value = snapshot.taskbarAppOrder { taskbarAppOrder = value }
            if let value = snapshot.taskbarGroups { taskbarGroups = value }
            if let value = snapshot.taskbarGroupingEnabled { taskbarGroupingEnabled = value }
            if let value = snapshot.taskbarAutoGroupNewApps { taskbarAutoGroupNewApps = value }
            if let value = snapshot.taskbarHiddenApps { taskbarHiddenApps = value }
            if let value = snapshot.taskbarHiddenIcon.flatMap(HiddenAppsIcon.init(rawValue:)) { taskbarHiddenIcon = value }
            if let value = snapshot.taskbarDisplayRules { taskbarDisplayRules = value }
            if let value = snapshot.taskbarEnabled { taskbarEnabled = value }

            if let value = snapshot.showMenuBarIcon { showMenuBarIcon = value }
            if let value = snapshot.hasDonated { hasDonated = value }
        }
    }

    /// Runs several changes and tells the rest of the app once, after the last one.
    private func batch(_ changes: () -> Void) {
        isBatching = true
        changes()
        isBatching = false
        announceChange()
    }

    // MARK: - Storage

    private func announceChange() {
        guard !isBatching else { return }
        NotificationCenter.default.post(name: .appSettingsDidChange, object: nil)
    }

    private func store(_ value: Any, _ key: Key) {
        defaults.set(value, forKey: key.rawValue)
        announceChange()
    }

    /// Stores the edge gap or the corner radius, and the version 1.5.0 shape that matches, so an
    /// older version of the app reads a close match.
    private func storeShape(_ value: Double, _ key: Key) {
        defaults.set(value, forKey: key.rawValue)
        defaults.set(taskbarCornerStyle.rawValue, forKey: Key.taskbarCornerStyle.rawValue)
        announceChange()
    }

    private func storeShortcuts() {
        let encodable = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(encodable) {
            defaults.set(data, forKey: Key.shortcuts.rawValue)
        }
        announceChange()
    }

    private func storeGroups() {
        if let data = try? JSONEncoder().encode(taskbarGroups) {
            defaults.set(data, forKey: Key.taskbarGroups.rawValue)
        }
        announceChange()
    }

    private func storeDisplayRules() {
        if let data = try? JSONEncoder().encode(taskbarDisplayRules) {
            defaults.set(data, forKey: Key.taskbarDisplayRules.rawValue)
        }
        announceChange()
    }

    private static func loadDisplayRules(from defaults: UserDefaults) -> [TaskbarDisplayRule] {
        guard let data = defaults.data(forKey: Key.taskbarDisplayRules.rawValue) else { return [] }
        return (try? JSONDecoder().decode([TaskbarDisplayRule].self, from: data)) ?? []
    }

    private static func loadGroups(from defaults: UserDefaults) -> [TaskbarGroup] {
        guard let data = defaults.data(forKey: Key.taskbarGroups.rawValue) else { return [] }
        return (try? JSONDecoder().decode([TaskbarGroup].self, from: data)) ?? []
    }

    private static func loadShortcuts(from defaults: UserDefaults) -> [ShortcutAction: KeyCombo] {
        guard let data = defaults.data(forKey: Key.shortcuts.rawValue),
              let decoded = try? JSONDecoder().decode([String: KeyCombo].self, from: data)
        else {
            return ShortcutAction.defaultShortcuts
        }
        var result: [ShortcutAction: KeyCombo] = [:]
        for (rawAction, combo) in decoded {
            if let action = ShortcutAction(rawValue: rawAction) {
                result[action] = combo
            }
        }
        return result
    }
}
