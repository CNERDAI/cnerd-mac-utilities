import SwiftUI

extension StatusBadge {
    static func level(for status: PermissionStatus) -> Level {
        switch status {
        case .granted: .good
        case .someApps, .denied: .attention
        case .notRequested, .unknown: .off
        }
    }
}

/// One macOS permission: what it is for, whether it is allowed, and the button to change that.
/// Every screen with a feature that needs a permission shows this same row.
struct PermissionRow: View {
    @Environment(AppEnvironment.self) private var environment
    private let permission: AppPermission

    init(_ permission: AppPermission) { self.permission = permission }

    var body: some View {
        let permissions = environment.permissions
        let status = permissions.status(of: permission)

        SettingRow(permission.title, description: permission.purpose) {
            HStack {
                StatusBadge(status.title, level: StatusBadge.level(for: status))
                    .fixedSize()
                if status == .granted {
                    Button("Manage…") { permissions.openSettings(for: permission) }
                        .help("Opens System Settings, where macOS lets you turn this off.")
                } else {
                    Button("Allow…") { permissions.request(permission) }
                        .buttonStyle(.borderedProminent)
                        // Reading the Desktop is what makes macOS ask, and Desktop Manager does the reading.
                        .disabled(permission == .desktopFolder && !environment.settings.desktopEnabled)
                }
            }
        }
        .onAppear { permissions.refresh() }
    }
}

/// Says what a missing Accessibility permission means for the switches around it.
struct PermissionNotice: View {
    @Environment(AppEnvironment.self) private var environment
    private let permission: AppPermission

    init(_ permission: AppPermission) { self.permission = permission }

    var body: some View {
        switch environment.permissions.status(of: permission) {
        case .denied:
            NoticeRow(text: "The features that need this do nothing until macOS allows it. Allow opens System Settings and shows what to do there. Only you can turn on the switch in System Settings. No app can do that for itself.", kind: .warning)
        case .someApps:
            NoticeRow(text: "macOS lets this app control some apps only. Windows of other apps stay where they are. Allow asks for all apps.", kind: .warning)
        case .granted, .notRequested, .unknown:
            EmptyView()
        }
    }
}
