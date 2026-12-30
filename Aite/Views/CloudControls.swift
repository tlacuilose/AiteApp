import SwiftUI

struct CloudControls: View {
    @Environment(Workspace.self) private var workspace
    @Binding var confirmSync: Bool

    var body: some View {
        Section {
            Toggle("Sync with iCloud", isOn: Binding(
                get: { workspace.enabled },
                set: { _ in confirmSync = true }
            ))
            .accessibilityIdentifier("cloudSync")
            .disabled(!workspace.supported || workspace.connecting)

            if workspace.enabled && !workspace.paused {
                Button("Sync Now") { Task { await workspace.syncNow() } }
                    .accessibilityIdentifier("syncNow")
                    .disabled(!workspace.canSync || workspace.refreshing)
            }
        } header: {
            Text("iCloud").textCase(nil)
        } footer: {
            if !workspace.supported {
                Text("This build saves data on this device only.")
            } else if workspace.paused {
                VStack(alignment: .leading, spacing: 5) {
                    switch workspace.syncProblem {
                    case .currency: Text("Different currencies. Sync is paused to protect your amounts. Keep this copy and contact support.")
                    case .oversized: Text("Your data is too large to sync. Keep this local copy and contact support before deleting anything.")
                    case .quota: Text("iCloud storage is full. Free up space in iCloud, then retry. Your changes are saved on this device.")
                    case .missing: Text("The original iCloud copy is missing. Keep this local copy and contact support before reinstalling.")
                    case .unreadable: Text("Aite can’t read the iCloud copy. Check for an app update or contact support. Keep this local copy.")
                    case nil: Text("iCloud sync is paused. Changes are saved on this device.")
                    }
                    Button("Retry") { Task { await workspace.syncNow() } }
                        .disabled(!workspace.canSync || workspace.refreshing)
                }
            } else if workspace.syncInProgress {
                Text("Syncing…")
            } else if workspace.enabled {
                if workspace.session?.pending == true || workspace.session?.dateDraft != nil {
                    Text("Saved on this device. Waiting to sync.")
                } else if let date = workspace.lastSynced {
                    Text("Last synced \(date.formatted(date: .abbreviated, time: .standard))")
                        .accessibilityIdentifier("lastSynced")
                } else {
                    Text("Waiting to sync.")
                }
            } else {
                Text("Keep your goals, savings and garden up to date across your devices.")
            }
        }
    }
}

// Keep alerts on the stable settings container, even if the list recycles its rows.
struct CloudAlerts: ViewModifier {
    @Environment(Workspace.self) private var workspace
    @Binding var confirmSync: Bool

    func body(content: Content) -> some View {
        content
        .alert(workspace.enabled ? Text("Turn Off iCloud Sync?") : Text("Sync with iCloud?"),
               isPresented: $confirmSync) {
            Button("Cancel", role: .cancel) {}
            if workspace.enabled {
                Button("Turn Off Sync") { workspace.disable() }
            } else {
                Button("Sync with iCloud") { Task { await workspace.enable() } }
            }
        } message: {
            if workspace.enabled {
                Text("The local copy will stay on this device even if you switch Apple Accounts. Future edits won’t sync. The iCloud copy will remain.")
            } else {
                Text("Sync goals, savings and garden with your private iCloud account. Changes and deletions sync across devices. Use the same currency on every device. Aite doesn’t convert amounts. You can turn sync off in Settings.")
            }
        }
        .alert("iCloud unavailable", isPresented: Binding(get: { workspace.unavailable }, set: { workspace.unavailable = $0 })) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text("Your data stays on this device. Check your iCloud account and try again in Settings.")
        }
    }
}
