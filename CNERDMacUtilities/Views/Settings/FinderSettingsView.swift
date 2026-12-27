import SwiftUI

struct FinderSettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var pendingHiddenFilesValue = false
    @State private var isConfirmingFinderRestart = false

    var body: some View {
        @Bindable var settings = environment.settings
        let finder = environment.finder

        SettingsPage(.finderEnhancements) {
            Section {
                SettingToggle(
                    title: "Enable Finder Enhancements",
                    description: "Turns the Finder tools on this page on or off.",
                    isOn: $settings.finderEnabled
                )
            }

            Section("Files") {
                Toggle(isOn: hiddenFilesBinding) {
                    SettingLabel(
                        title: "Show Hidden Files",
                        description: "Shows files and folders that macOS normally hides, such as names that start with a period. Finder restarts when this changes."
                    )
                }
                .disabled(finder.isRestartingFinder)

                if finder.isRestartingFinder {
                    NoticeRow(text: "Restarting Finder…")
                } else if let message = finder.hiddenFilesMessage {
                    NoticeRow(text: message, kind: .warning)
                }
            }
            .disabled(!settings.finderEnabled)

            Section {
                Toggle(isOn: Binding(
                    get: { environment.finderMenu.isEnabled },
                    set: { environment.finderMenu.setEnabled($0) }
                )) {
                    SettingLabel(
                        title: "Copy Path in Finder's Right-Click Menu",
                        description: "Right-click a file or folder in Finder for Copy Path (the folder it is in) and Copy Path with File Name (the full path). Right-click the empty part of a Finder window to copy that folder's path. Paste it into any document, Terminal, or a Go to Folder box."
                    )
                }
                if let message = environment.finderMenu.message {
                    NoticeRow(text: message, kind: .warning)
                    Button("Open Finder Extensions Settings") { environment.finderMenu.openExtensionSettings() }
                }
            } header: {
                Text("Finder Right-Click Menu")
            } footer: {
                Text("macOS decides where in the menu the two items show. The menu works even while this app is not running. Finder hides it in iCloud Drive, OneDrive, and other cloud folders. There, use Copy Path (Cloud) and Copy Path with File Name (Cloud), at the bottom of the menu or under Services. Hold Option in Finder's own menu for Apple's Copy as Pathname.")
            }

            Section {
                SettingRow("Search", description: "Right-click Finder on the taskbar and choose Search, or use Search in the menu bar icon. Type a few letters of an app, a file, or a folder. Return opens it, Command-Return shows it in Finder, Esc closes.") {
                    Button {
                        finder.showSearch()
                    } label: {
                        Label("Search…", systemImage: "magnifyingglass")
                    }
                }
            } header: {
                Text("Search")
            }
            .disabled(!settings.finderEnabled)

            RecentFoldersSection()

            Section {
                SettingRow("Copy Selected File Path", description: "Copies the full path of the files or folders selected in Finder to the clipboard.") {
                    Button {
                        finder.copySelectionPath()
                    } label: {
                        Label("Copy Path", systemImage: AppSymbol.copy)
                    }
                }

                switch finder.lastCopyResult {
                case .copied(let paths):
                    NoticeRow(text: copiedText(paths), kind: .success)
                case .failure(let message):
                    NoticeRow(text: message, kind: .warning)
                case nil:
                    EmptyView()
                }
                PermissionRow(.finderAutomation)
            } header: {
                Text("Copy File Path")
            } footer: {
                Text("Select items in Finder first. macOS asks once for permission to let this app talk to Finder. The same command is in the menu bar icon.")
            }
            .disabled(!settings.finderEnabled)

            Section {
                ForEach(finder.quickFolders) { folder in
                    LabeledContent {
                        HStack {
                            Button("Open") { finder.open(folder) }
                                .accessibilityLabel("Open \(folder.title) in Finder")
                            if folder.isCustom {
                                Button("Remove") { finder.removeFolder(folder) }
                                    .accessibilityLabel("Remove \(folder.title) from the quick folders")
                            }
                        }
                    } label: {
                        Label {
                            SettingLabel(title: folder.title, description: folder.url.path)
                        } icon: {
                            Image(systemName: folder.symbolName)
                                .foregroundStyle(.tint)
                        }
                    }
                }
                SettingRow("Add a Folder", description: "Pick any folder, and it joins the list. Pick several at once if you like.") {
                    Button {
                        finder.addFoldersWithPanel()
                    } label: {
                        Label("Add Folder…", systemImage: AppSymbol.add)
                    }
                }
            } header: {
                Text("Quick Folders")
            } footer: {
                Text("These folders are also in Finder's right-click menu on the taskbar, where Add Folder is one click away. Removing a folder here only takes it off the list. The folder itself is not touched.")
            }
            .disabled(!settings.finderEnabled)
        }
        .onAppear {
            finder.refreshHiddenFilesState()
            environment.finderMenu.refresh()
        }
        .confirmationDialog(
            "Restart Finder?",
            isPresented: $isConfirmingFinderRestart
        ) {
            Button("Restart Finder") {
                finder.setHiddenFilesVisible(pendingHiddenFilesValue)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Finder has to restart to \(pendingHiddenFilesValue ? "show" : "hide") hidden files. Finder windows close and reopen. Let any file copies finish first.")
        }
    }

    /// The switch always shows Finder's real setting. A change is applied only after confirmation.
    private var hiddenFilesBinding: Binding<Bool> {
        Binding(
            get: { environment.finder.hiddenFilesVisible },
            set: { newValue in
                pendingHiddenFilesValue = newValue
                isConfirmingFinderRestart = true
            }
        )
    }

    private func copiedText(_ paths: [String]) -> String {
        guard let first = paths.first else { return "Nothing copied." }
        if paths.count == 1 { return "Copied: \(first)" }
        return "Copied \(paths.count) paths, starting with: \(first)"
    }
}

/// Clearing Finder's Recent Folders, on the Finder Enhancements page.
private struct RecentFoldersSection: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        let recent = environment.recentFolders

        Section {
            Toggle(isOn: Binding(
                get: { environment.settings.finderClearsRecentFolders },
                set: { recent.setAutomatic($0) }
            )) {
                SettingLabel(
                    title: "Keep Finder's Recent Folders Cleared",
                    description: "Clears the list of folders in the menu of Finder's icon in the Apple Dock. It is cleared when you turn this on, then once a day while this app is running."
                )
            }
            SettingRow("Clear Recent Folders", description: "Clears the list once, right now.") {
                Button("Clear Now") { Task { await recent.clear() } }
                    .disabled(recent.isClearing)
            }
            if let outcome = recent.lastOutcome {
                NoticeRow(text: Self.text(for: outcome), kind: outcome.isDone ? .success : .warning)
                if outcome == .needsPermission {
                    PermissionRow(.accessibility)
                }
            }
        } header: {
            Text("Finder's Recent Folders")
        } footer: {
            Text("This also empties Go > Recent Folders in Finder, because it is the same list. It can't be undone. The folders themselves are not touched. Needs the Accessibility permission.")
        }
        .disabled(!environment.settings.finderEnabled)
    }

    private static func text(for outcome: RecentFoldersService.Outcome) -> String {
        switch outcome {
        case .cleared(let count): count == 1 ? "Cleared 1 folder." : "Cleared \(count) folders."
        case .alreadyEmpty: "The list is already empty."
        case .needsPermission: "Allow Accessibility for this app first."
        case .finderNotRunning: "Finder is not running. Open Finder and try again."
        case .commandNotFound: "Finder's Clear Menu command was not found, so nothing was changed. Use Go > Recent Folders > Clear Menu in Finder."
        case .notCleared: "Finder did not clear the list. Use Go > Recent Folders > Clear Menu in Finder."
        }
    }
}
