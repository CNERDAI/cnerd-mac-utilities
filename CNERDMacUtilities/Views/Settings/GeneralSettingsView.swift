import SwiftUI

struct GeneralSettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @State private var showsTrademarks = false

    var body: some View {
        @Bindable var settings = environment.settings
        let loginItem = environment.loginItem
        let transfer = environment.transfer

        SettingsPage(.generalSettings) {
            Section("Startup") {
                Toggle(isOn: Binding(
                    get: { loginItem.isEnabled },
                    set: { loginItem.setEnabled($0) }
                )) {
                    SettingLabel(
                        title: "Launch at Login",
                        description: "Starts CNERD Mac Utilities when you log in to your Mac."
                    )
                }

                if loginItem.needsApproval {
                    NoticeRow(text: "macOS needs your approval before this app can start at login.", kind: .warning)
                    Button("Open Login Items Settings") { loginItem.openSystemSettings() }
                }
                if let error = loginItem.lastError {
                    NoticeRow(text: "Launch at Login could not be changed: \(error)", kind: .warning)
                }

                SettingToggle(
                    title: "Show Menu Bar Icon",
                    description: "Gives quick access to window actions. It also lets you reopen this window after closing it, since the app keeps running in the background.",
                    isOn: $settings.showMenuBarIcon
                )
            }

            Section("Appearance") {
                SettingRow("Appearance", description: "Follows your macOS Light or Dark setting automatically.") {
                    Text(colorScheme == .dark ? "Dark" : "Light")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                SettingRow("Permissions", description: "What macOS lets this app do, with a switch for each feature that uses it.") {
                    Button("Open Permissions") { environment.navigation.selection = .permissions }
                }
            } footer: {
                Text("CNERD Mac Utilities collects no data. Its only network connection is the update check below, which asks GitHub for the newest version.")
            }

            Section {
                SettingRow(
                    "Export Settings",
                    description: "Saves your whole setup to one file: the taskbar with its apps and groups, the keyboard shortcuts, and every switch. Copy the file to another Mac and import it there."
                ) {
                    Button("Export…") { transfer.exportWithPanel() }
                }
                SettingRow(
                    "Import Settings",
                    description: "Replaces the settings on this Mac with the ones in a settings file. Your current settings are saved first, so you can undo."
                ) {
                    Button("Import…") { transfer.importWithPanel() }
                }
                if transfer.canUndoImport {
                    SettingRow(
                        "Undo Last Import",
                        description: "Puts back the settings this Mac had before the last import."
                    ) {
                        Button("Undo") { transfer.undoLastImport() }
                    }
                }
                if let notice = transfer.notice {
                    NoticeRow(text: notice.text, kind: notice.isProblem ? .warning : .success)
                }
            } header: {
                Text("Back Up and Transfer")
            } footer: {
                Text("Permissions and Launch at Login are not part of the file, because macOS asks for those on each Mac. The file never leaves your Mac unless you send it.")
            }

            UpdatesSection()

            Section {
                BrandHeader()
                LabeledContent("License") {
                    Link(AppInfo.licenseSummary, destination: AppInfo.licenseURL)
                        .help("Read the license on GitHub")
                }
                LabeledContent("Source Code") {
                    Link("GitHub", destination: AppInfo.sourceURL)
                        .help("Open the project on GitHub")
                }
                LabeledContent("Support Development") {
                    DonateMenu()
                }
                SettingToggle(
                    title: "I Have Donated",
                    description: "Swaps the Donate button in the sidebar and the menu bar for a thank-you. This is on the honor system. Nothing is checked or sent.",
                    isOn: $settings.hasDonated
                )
                LabeledContent("Names and Trademarks") {
                    Button("Read…") { showsTrademarks = true }
                }
            } header: {
                Text("About")
            } footer: {
                Text(AppInfo.trademarkSummary)
            }
        }
        .sheet(isPresented: $showsTrademarks) {
            TrademarkSheet()
        }
        .onAppear {
            loginItem.refresh()
        }
    }
}

/// Check for Updates, on the General Settings page.
private struct UpdatesSection: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        @Bindable var settings = environment.settings
        let updates = environment.updates

        Section {
            SettingRow("Version \(AppInfo.versionDisplay)", description: "Updates come from the project's releases on GitHub. Each one is checked for CNERD AI's signature and Apple's notarization before it is installed.") {
                Button("Check for Updates") {
                    Task { await updates.check(.settingsPage) }
                }
                .disabled(updates.isBusy)
            }
            SettingToggle(
                title: "Check for Updates Automatically",
                description: "Once a day, asks GitHub whether a newer version is out, and asks you before installing it. Nothing about you or your Mac is sent.",
                isOn: $settings.updatesCheckAutomatically
            )
            switch updates.state {
            case .idle:
                EmptyView()
            case .checking:
                NoticeRow(text: "Checking GitHub…")
            case .upToDate:
                NoticeRow(text: "You have the newest version.", kind: .success)
            case .available(let update):
                SettingRow("Version \(update.version) is available", description: update.notes) {
                    HStack {
                        Button("Release Notes") { NSWorkspace.shared.open(update.pageURL) }
                        if updates.canInstall {
                            Button("Install and Relaunch") { Task { await updates.install(update) } }
                                .buttonStyle(.borderedProminent)
                        } else {
                            Button("Download") { NSWorkspace.shared.open(update.pageURL) }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                }
            case .installing(let update):
                NoticeRow(text: "Downloading and checking version \(update.version). The app restarts when it is ready.")
            case .failed(let message):
                NoticeRow(text: message, kind: .warning)
            }
        } header: {
            Text("Updates")
        }
    }
}
