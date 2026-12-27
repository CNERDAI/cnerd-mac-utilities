import AppKit
import SwiftUI

/// This app's own pop-up next to System Settings, with the steps for one permission.
/// macOS often shows no prompt of its own and does not tell the app so.
@MainActor
final class PermissionGuide {
    private var panel: NSPanel?

    func show(_ permission: AppPermission, permissions: PermissionsService) {
        close()
        let view = PermissionGuideView(permission: permission, permissions: permissions) { [weak self] in self?.close() }
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = .preferredContentSize
        let panel = NSPanel(contentViewController: hosting)
        panel.styleMask = [.titled, .closable, .nonactivatingPanel]
        panel.title = "Allow \(permission.title)"
        panel.level = .floating
        // System Settings is the app in front while this is read.
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hosting.view.layoutSubtreeIfNeeded()
        panel.setContentSize(hosting.view.fittingSize)
        let mouse = NSEvent.mouseLocation
        if let area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: area.maxX - panel.frame.width - 20, y: area.maxY - 20))
        }
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func close() {
        panel?.close()
        panel = nil
    }
}

struct PermissionGuideView: View {
    let permission: AppPermission
    let permissions: PermissionsService
    let close: () -> Void

    var body: some View {
        let isGranted = permissions.status(of: permission) == .granted

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(isGranted ? "\(permission.title) is allowed" : "Turn this on in System Settings")
                        .font(.headline)
                    Text(permission.purpose)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if isGranted {
                NoticeRow(text: "Done. The features that need it work now.", kind: .success)
            } else {
                ForEach(Array(permission.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1).").foregroundStyle(.secondary).monospacedDigit()
                        Text(step).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            HStack {
                StatusBadge(permissions.status(of: permission).title, level: StatusBadge.level(for: permissions.status(of: permission)))
                Spacer()
                if !isGranted {
                    Button("Open System Settings") { permission.settingsPane.open() }
                }
                Button(isGranted ? "Done" : "Close", action: close)
            }
        }
        .padding(18)
        .frame(width: 400)
    }
}
