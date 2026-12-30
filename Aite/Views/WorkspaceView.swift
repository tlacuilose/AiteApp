import SwiftUI
import CloudKit

struct WorkspaceView: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    @Bindable var workspace: Workspace

    var body: some View {
        Group {
            if let session = workspace.session {
                AiteView(session: session)
                    .environment(\.locale, session.data.displayLocale(locale))
                    .environment(session)
                    .id(ObjectIdentifier(session))
                    .environment(workspace)
            } else if workspace.failed {
                ContentUnavailableView {
                    Label("Error", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Your saved data couldn’t be opened. If a transfer was interrupted, use the original iCloud account.")
                } actions: {
                    Button("Retry") { Task { await workspace.resolve() } }
                    if !workspace.enabled {
                        Button("Sync with iCloud") { Task { await workspace.enable() } }
                    }
                }
            } else { ProgressView() }
        }
        #if os(macOS)
        .overlay(alignment: .topTrailing) {
            if workspace.refreshing {
                ProgressView("Syncing…").controlSize(.small)
                    .padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .padding().allowsHitTesting(false)
            }
        }
        #endif
        .task { await workspace.resolve() }
        .alert("Sync with iCloud?", isPresented: $workspace.offer) {
            Button("Keep on This Device", role: .cancel) { workspace.stayLocal() }
            Button("Sync with iCloud") { Task { await workspace.enable() } }
        } message: {
            Text("Sync goals, savings and garden with your private iCloud account. Changes and deletions sync across devices. An existing iCloud start date takes priority and may undo local claims. Aite doesn’t convert amounts. You can turn sync off in Settings.")
        }
        .alert("iCloud unavailable", isPresented: Binding(
            get: { workspace.unavailable && !workspace.settingsPresented },
            set: { if !workspace.settingsPresented { workspace.unavailable = $0 } }
        )) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text("Your data stays on this device. Check your iCloud account and try again in Settings.")
        }
        .onChange(of: phase) { _, value in
            if value == .active { Task { await workspace.resolve() } }
            if value == .background { workspace.finishEditing() }
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            workspace.resetAccount()
        }
        #endif
        .alert("Sync this device’s data with iCloud?", isPresented: $workspace.askingToCombine) {
            Button("Keep on This Device", role: .cancel) { workspace.stayLocal() }
            Button("Sync with iCloud") { Task { await workspace.combine() } }
        } message: {
            Text("Combine local data with iCloud? If the start dates differ, the account’s date wins and claims based on the replaced date may be undone.")
        }
    }
}

enum EditorDestination<Item: Identifiable>: Identifiable {
    case add
    case edit(Item)

    var item: Item? {
        if case .edit(let item) = self { return item }
        return nil
    }

    var id: Item.ID? { item?.id }
}
