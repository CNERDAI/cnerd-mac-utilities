import SwiftUI

struct TaskbarSettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var dockSizeDraft = 0.3
    @State private var isConfirmingDockOff = false

    var body: some View {
        @Bindable var settings = environment.settings
        let taskbar = environment.taskbar

        SettingsPage(.taskbar) {
            Section {
                Picker(selection: Binding(
                    get: { taskbar.barMode },
                    set: { taskbar.switchBar(to: $0) }
                )) {
                    ForEach(BarMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                } label: {
                    SettingLabel(
                        title: "Bar in Use",
                        description: "Apple Dock hides the taskbar and brings the Dock back. Taskbar puts everything back the way it was. You can also switch from the menu bar icon, or by right-clicking this app's Dock icon or the taskbar's Applications button."
                    )
                }
                .pickerStyle(.segmented)

                SettingToggle(
                    title: "Show Taskbar",
                    description: "Adds a bar along one edge of the screen with your apps. Click an app to open it or bring it forward. Click the app in front to hide it.",
                    // Through the bar switch, so turning the taskbar off also brings back a Dock
                    // that was turned off. Setting it directly left the Mac with neither.
                    isOn: Binding(
                        get: { settings.taskbarEnabled },
                        set: { taskbar.switchBar(to: $0 ? .taskbar : .appleDock) }
                    )
                )
            }

            barSection(settings: settings, taskbar: taskbar)
            lookSection(settings: settings)
            appsSection(settings: settings)
            dockSection(taskbar: taskbar)
        }
        .onAppear {
            taskbar.refreshDockState()
            dockSizeDraft = taskbar.dockSize
        }
        .onChange(of: taskbar.dockSize) { _, newValue in
            dockSizeDraft = newValue
        }
        .confirmationDialog("Turn off the macOS Dock?", isPresented: $isConfirmingDockOff) {
            Button("Turn Off the Dock") { taskbar.setDockTurnedOff(true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The Dock restarts and then stays hidden, even when the pointer touches its edge. Apple has no official switch for this, so it uses an unofficial Dock setting. Turn this switch off at any time to bring the Dock back. Command-Tab and Mission Control keep working.")
        }
    }

    // MARK: - Sections

    private func barSection(settings: AppSettings, taskbar: TaskbarController) -> some View {
        @Bindable var settings = settings
        return Section {
            Picker(selection: $settings.taskbarDisplayMode) {
                ForEach(TaskbarDisplayMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            } label: {
                SettingLabel(title: "Show On", description: "The main display is the one with the menu bar.")
            }

            Picker(selection: $settings.taskbarAppScope) {
                ForEach(TaskbarAppScope.allCases) { scope in
                    Text(scope.title).tag(scope)
                }
            } label: {
                SettingLabel(
                    title: "Show Apps On",
                    description: "With a taskbar on more than one display, each taskbar can show only the apps that have a window on its display. An app with no window showing stays where it was last seen. Apps that are not open show on the main taskbar."
                )
            }
            .disabled(settings.taskbarDisplayMode == .mainDisplayOnly)

            Picker(selection: $settings.taskbarPosition) {
                ForEach(TaskbarPosition.allCases) { position in
                    Text(position.title).tag(position)
                }
            } label: {
                SettingLabel(title: "Position", description: "Which edge of the screen the taskbar uses. This is separate from the Dock's position. You can also press and hold an empty part of the taskbar and drag it to another edge.")
            }

            SettingToggle(
                title: "Glass Background",
                description: "Gives the taskbar a see-through glass look. Turn off for a solid bar.",
                isOn: $settings.taskbarGlassBackground
            )

            SettingToggle(
                title: "Keep Windows Clear of the Taskbar",
                description: "Window Manager's maximize and snap stop at the edge of the taskbar instead of going behind it.",
                isOn: $settings.taskbarReserveSpace
            )

            if settings.taskbarEnabled {
                if taskbar.visibleBarCount == 0 {
                    NoticeRow(text: "No connected display matches this setting, so no taskbar is showing.", kind: .warning)
                } else {
                    NoticeRow(
                        text: taskbar.visibleBarCount == 1 ? "Showing on 1 display." : "Showing on \(taskbar.visibleBarCount) displays.",
                        kind: .success
                    )
                }
            }
        } header: {
            Text("Taskbar")
        } footer: {
            Text("The taskbar always sits in the free space next to the Dock. When the Dock hides or is turned off, the taskbar slides into its place. macOS only lets the Dock reserve screen space, so windows sized by hand can sit behind the taskbar.")
        }
        .disabled(!settings.taskbarEnabled)
    }

    private func lookSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        let isHorizontal = settings.taskbarPosition.isHorizontal
        return Section {
            Picker(selection: Binding(
                get: { settings.taskbarStyle },
                set: { settings.applyStyle($0) }
            )) {
                ForEach(TaskbarStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            } label: {
                SettingLabel(
                    title: "Style",
                    description: "Windows Taskbar runs edge to edge. Apple Dock is short, centered, and rounded, with names when you point at an icon. Moving a slider below makes it Custom."
                )
            }
            .pickerStyle(.segmented)

            Picker(selection: Binding(
                get: { settings.taskbarLengthMode },
                set: { value in
                    settings.taskbarLengthMode = value
                    settings.markTaskbarStyleCustom()
                }
            )) {
                ForEach(TaskbarLengthMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            } label: {
                SettingLabel(
                    title: "Bar Length",
                    description: "Full Width runs the whole edge. Fit to Icons is only as long as what is on it, and grows and shrinks as apps open and quit."
                )
            }

            Picker(selection: Binding(
                get: { settings.taskbarAlignment },
                set: { value in
                    settings.taskbarAlignment = value
                    settings.markTaskbarStyleCustom()
                }
            )) {
                ForEach(TaskbarAlignment.allCases) { alignment in
                    Text(alignment.title(isHorizontal: isHorizontal)).tag(alignment)
                }
            } label: {
                SettingLabel(
                    title: "Alignment",
                    description: settings.taskbarLengthMode == .fit
                        ? "Where the bar sits along its edge of the screen."
                        : "Where the icons sit along the bar. Center puts the buttons and apps together in the middle."
                )
            }

            TaskbarSpacingRow(
                title: "Icon Spacing", description: "Space between two apps.",
                value: settings.taskbarIconSpacing, range: TaskbarMetrics.iconSpacingRange
            ) { settings.taskbarIconSpacing = $0 } changed: { settings.markTaskbarStyleCustom() }

            TaskbarSpacingRow(
                title: "Bar Padding", description: "Space between the icons and the long edges of the bar. More makes the bar thicker.",
                value: settings.taskbarBarPadding, range: TaskbarMetrics.barPaddingRange
            ) { settings.taskbarBarPadding = $0 } changed: { settings.markTaskbarStyleCustom() }

            TaskbarSpacingRow(
                title: "End Padding", description: "Space before the first button and after the last one.",
                value: settings.taskbarEndPadding, range: TaskbarMetrics.endPaddingRange
            ) { settings.taskbarEndPadding = $0 } changed: { settings.markTaskbarStyleCustom() }

            TaskbarSpacingRow(
                title: "Edge Gap", description: "How far the bar floats off the edge of the screen. Zero sits it on the edge.",
                value: settings.taskbarEdgeGap, range: TaskbarMetrics.edgeGapRange
            ) { settings.taskbarEdgeGap = $0 } changed: { settings.markTaskbarStyleCustom() }

            TaskbarSpacingRow(
                title: "Corner Radius", description: "Zero for square corners. Higher is rounder, up to fully round ends.",
                value: settings.taskbarCornerRadius, range: TaskbarMetrics.cornerRadiusRange
            ) { settings.taskbarCornerRadius = $0 } changed: { settings.markTaskbarStyleCustom() }

            HStack {
                Spacer()
                Button("Reset Spacing") { settings.resetTaskbarSpacing() }
                    .disabled(settings.taskbarMetrics == .standard)
            }
        } header: {
            Text("Look and Spacing")
        } footer: {
            Text("The taskbar follows each slider as you drag it. Reset Spacing puts the sliders, Bar Length, and Alignment back to the Windows Taskbar numbers. Windows keep clear of the whole edge the taskbar is on, even when the bar is short.")
        }
        .disabled(!settings.taskbarEnabled)
    }

    private func appsSection(settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            TaskbarIconSizeRow(settings: settings)

            SettingToggle(
                title: "Show Applications Button",
                description: "The button at the start of the taskbar that opens the Applications folder. Turn it off for a shorter bar. Right-click any app or an empty part of the taskbar to reach these settings.",
                isOn: $settings.taskbarShowApplicationsButton
            )

            SettingToggle(
                title: "Show App Names",
                description: "Shows each app's name with its icon. Turn off for icons only.",
                isOn: $settings.taskbarShowAppNames
            )

            SettingToggle(
                title: "Show App Names on Hover",
                description: "Shows an app's name beside the taskbar while the pointer is on its icon, the way the Dock does. Only when the name is not already on the bar.",
                isOn: $settings.taskbarHoverNames
            )

            Picker(selection: $settings.taskbarNamePosition) {
                ForEach(TaskbarNamePosition.allCases) { position in
                    Text(position.title).tag(position)
                }
            } label: {
                SettingLabel(title: "App Name Position", description: "Where the name sits next to the icon.")
            }
            .disabled(!settings.taskbarShowAppNames)

            Picker(selection: $settings.taskbarNameSize) {
                ForEach(TaskbarNameSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            } label: {
                SettingLabel(title: "App Name Size", description: "The text size of app names.")
            }
            .disabled(!settings.taskbarShowAppNames)

            SettingToggle(
                title: "Show Trash",
                description: "Adds the Trash at the end of the taskbar. Click it to open the Trash in Finder. Right-click it to empty the Trash or eject a disk.",
                isOn: $settings.taskbarShowTrash
            )

            SettingToggle(
                title: "Bounce Icons",
                description: "An app's icon bounces while the app opens, while the app bounces in the Dock to ask for you, and a few times when the app has something new for you.",
                isOn: $settings.taskbarBounceIcons
            )

            SettingToggle(
                title: "Show Badges",
                description: "Shows the red badge the Dock shows on an app, such as the number of unread messages.",
                isOn: $settings.taskbarShowBadges
            )

            if settings.taskbarBounceIcons || settings.taskbarShowBadges, !environment.permissions.isAccessibilityTrusted {
                NoticeRow(
                    text: "Badges and bouncing are read from the Dock, and macOS requires the Accessibility permission for that. Allow it in General Settings. Until then no badges show, and icons only bounce while an app opens.",
                    kind: .warning
                )
            }
        } header: {
            Text("Apps on the Taskbar")
        } footer: {
            Text("When the apps do not fit on a taskbar, their names are hidden first and then the icons get smaller. Apps that still do not fit go behind a More button at the end of the apps. Drag an app along the taskbar to move it. The order is saved. Right-click an app for Keep in Taskbar, Show All Windows, Show in Finder, Hide, and Quit. Groups and the order of apps are in App Icon Controls. Right-click an empty part of the taskbar, or the Applications button at its start, for Add Icons, Position on Screen, and the way back to this screen.")
        }
        .disabled(!settings.taskbarEnabled)
    }

    private func dockSection(taskbar: TaskbarController) -> some View {
        Section {
            Toggle(isOn: Binding(
                get: { taskbar.isDockTurnedOff },
                set: { turnOff in
                    if turnOff {
                        isConfirmingDockOff = true
                    } else {
                        taskbar.setDockTurnedOff(false)
                    }
                }
            )) {
                SettingLabel(
                    title: "Turn Off the macOS Dock",
                    description: "Hides the Dock completely so only the taskbar shows. Turn this off whenever you need the Dock back. Only available while a taskbar is showing, so the Mac always has one or the other."
                )
            }
            // With no taskbar on screen, turning the Dock off would leave the Mac with neither.
            .disabled(!taskbar.isDockTurnedOff && taskbar.visibleBarCount == 0)

            Toggle(isOn: Binding(
                get: { taskbar.dockAutoHide },
                set: { taskbar.setDockAutoHide($0) }
            )) {
                SettingLabel(
                    title: "Automatically Hide the Dock",
                    description: "The Dock slides away until the pointer reaches its edge of the screen."
                )
            }
            .disabled(taskbar.isDockTurnedOff)

            Picker(selection: Binding(
                get: { taskbar.dockPosition },
                set: { taskbar.setDockPosition($0) }
            )) {
                ForEach(DockPosition.allCases) { position in
                    Text(position.title).tag(position)
                }
            } label: {
                SettingLabel(title: "Dock Position", description: "Which edge of the screen the Dock uses.")
            }

            LabeledContent {
                Slider(value: $dockSizeDraft, in: 0...1, onEditingChanged: { editing in
                    if !editing { taskbar.setDockSize(dockSizeDraft) }
                })
                .frame(width: 200)
                .accessibilityLabel("Dock size")
            } label: {
                SettingLabel(title: "Dock Size", description: "Applied when you release the slider.")
            }

            if let message = taskbar.dockMessage {
                NoticeRow(text: message, kind: .warning)
            }
        } header: {
            Text("macOS Dock")
        } footer: {
            Text("Auto-hide, position, and size change the real Dock through System Events. macOS asks once for permission. macOS shows the Dock on one display at a time and offers no way to change that.")
        }
    }
}

/// A spacing slider with its value in points. The taskbar follows as the slider is dragged.
private struct TaskbarSpacingRow: View {
    let title: String
    let description: String
    let value: Double
    let range: ClosedRange<Double>
    let set: (Double) -> Void
    /// Called after a change made by hand.
    let changed: () -> Void

    init(
        title: String, description: String, value: Double, range: ClosedRange<Double>,
        set: @escaping (Double) -> Void, changed: @escaping () -> Void
    ) {
        self.title = title
        self.description = description
        self.value = value
        self.range = range
        self.set = set
        self.changed = changed
    }

    var body: some View {
        LabeledContent {
            HStack(spacing: 8) {
                Slider(
                    value: Binding(
                        get: { value },
                        set: { newValue in
                            let points = TaskbarMetrics.clamped(newValue, to: range)
                            guard points != value else { return }
                            set(points)
                            changed()
                        }
                    ),
                    in: range
                )
                .frame(width: 200)
                .accessibilityLabel(title)

                Text("\(Int(value)) pt")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }
        } label: {
            SettingLabel(title: title, description: description)
        }
    }
}
