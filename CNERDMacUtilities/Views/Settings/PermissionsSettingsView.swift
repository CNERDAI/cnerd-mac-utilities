import SwiftUI

/// Every macOS permission in one place, each with the switches of the features that use it.
struct PermissionsSettingsView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var settings = environment.settings

        SettingsPage(.permissions) {
            Section {
                PermissionRow(.accessibility)
                PermissionNotice(.accessibility)
                SettingToggle(
                    title: "Window Manager",
                    description: "All window features. The four switches below belong to it.",
                    isOn: $settings.windowManagerEnabled
                )
                Group {
                    SettingToggle(
                        title: "Windows-Style Maximize",
                        description: "Fills the desktop without entering Full Screen.",
                        isOn: $settings.maximizeEnabled
                    )
                    SettingToggle(
                        title: "Use the Green Window Button (Beta)",
                        description: "The green button maximizes instead of entering Full Screen.",
                        isOn: $settings.greenButtonEnabled
                    )
                    .disabled(!settings.maximizeEnabled)
                    SettingToggle(
                        title: "Window Snapping",
                        description: "Left half, right half, and center.",
                        isOn: $settings.snappingEnabled
                    )
                    SettingToggle(
                        title: "Window Keyboard Shortcuts",
                        description: "Move windows with keys from any app.",
                        isOn: $settings.windowShortcutsEnabled
                    )
                }
                .disabled(!settings.windowManagerEnabled)
                Group {
                    SettingToggle(
                        title: "Taskbar Badges",
                        description: "Shows the Dock's red badges on the taskbar.",
                        isOn: $settings.taskbarShowBadges
                    )
                    SettingToggle(
                        title: "Taskbar Bouncing Icons",
                        description: "Icons bounce along with the Dock.",
                        isOn: $settings.taskbarBounceIcons
                    )
                }
                .disabled(!settings.taskbarEnabled)
                Toggle(isOn: Binding(
                    get: { settings.finderClearsRecentFolders },
                    set: { environment.recentFolders.setAutomatic($0) }
                )) {
                    SettingLabel(
                        title: "Keep Finder's Recent Folders Cleared",
                        description: "Clears the list when you turn this on, then once a day. It can't be undone."
                    )
                }
                .disabled(!settings.finderEnabled)
            }

            Section {
                PermissionRow(.finderAutomation)
                PermissionNotice(.finderAutomation)
                SettingToggle(
                    title: "Finder Enhancements",
                    description: "All Finder tools. Copy Selected File Path is the one that uses this permission.",
                    isOn: $settings.finderEnabled
                )
            }

            Section {
                PermissionRow(.systemEvents)
                PermissionNotice(.systemEvents)
                SettingRow("Dock Switches", description: "Used only at the moment you change the Dock's auto-hide, position, or size.") {
                    Button("Open Taskbar & Dock") { environment.navigation.selection = .taskbar }
                }
            }

            Section {
                PermissionRow(.desktopFolder)
                PermissionNotice(.desktopFolder)
                SettingToggle(
                    title: "Desktop Manager",
                    description: "Lists the files on your Desktop and shows your displays.",
                    isOn: $settings.desktopEnabled
                )
            } footer: {
                Text("The switches here turn this app's features on and off right away. The permissions themselves belong to macOS: Allow and Manage open the right list in System Settings, and you turn the switch on or off there.")
            }
        }
    }
}
