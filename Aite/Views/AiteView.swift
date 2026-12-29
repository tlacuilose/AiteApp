import SwiftUI
import CloudKit
import CanopyKit

struct AiteView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingSettings = false
    @State private var failure: String?
    let session: AiteSession

    var body: some View {
        HomeView(openSettings: { showingSettings = true })
            .environment(session)
            .sheet(isPresented: $showingSettings, onDismiss: { refresh(); workspace.offerIfNeeded() }) {
                SettingsView(configuration: session, onDone: { showingSettings = false })
                    .onAppear { workspace.settingsPresented = true }
                    .onDisappear { workspace.settingsPresented = false }
                    .presentationDragIndicator(.visible)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refresh() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                if scenePhase == .active { refresh() }
            }
            .alert("Error", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("Ok", role: .cancel) {}
            } message: { Text(failure ?? "") }
    }

    private func refresh() {
        do { try session.refresh() } catch { failure = error.localizedDescription }
    }
}

struct WorkspaceView: View {
    @Environment(\.scenePhase) private var phase
    @Bindable var workspace: Workspace

    var body: some View {
        Group {
            if let session = workspace.session {
                AiteView(session: session)
                    .id(ObjectIdentifier(session))
                    .environment(workspace)
            } else if workspace.failed {
                ContentUnavailableView {
                    Label("Error", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("Your saved data couldn’t be opened. If a transfer was interrupted, use the original iCloud account.")
                } actions: {
                    Button("Retry") { Task { await workspace.resolve() } }
                    if !workspace.enabled && workspace.supported {
                        Button("Sync with iCloud") { Task { await workspace.enable() } }
                    }
                }
            } else { ProgressView() }
        }
        .task { await workspace.resolve() }
        .alert("Sync with iCloud?", isPresented: $workspace.offer) {
            Button("Keep on This Device", role: .cancel) { workspace.stayLocal() }
            Button("Sync with iCloud") { Task { await workspace.enable() } }
        } message: {
            Text("Sync goals, savings and garden with your private iCloud account. Changes and deletions sync across devices. Use the same currency on every device. Aite doesn’t convert amounts. You can turn sync off in Settings.")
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
        }
        .onReceive(NotificationCenter.default.publisher(for: .CKAccountChanged)) { _ in
            workspace.resetAccount()
        }
        .alert("Sync this device’s data with iCloud?", isPresented: $workspace.askingToCombine) {
            Button("Keep on This Device", role: .cancel) { workspace.stayLocal() }
            Button("Sync with iCloud") { Task { await workspace.combine() } }
        } message: {
            Text("This device has local goals or savings. Sync them with the current iCloud account?")
        }
    }
}

#if DEBUG
struct FixtureView: View {
    @State private var session: AiteSession?
    @State private var workspace = Workspace(fixture: true)
    let goalsService: GoalsServiceProtocol
    let savingsService: SavingsServiceProtocol

    var body: some View {
        Group {
            if let session { AiteView(session: session).environment(workspace) } else { ProgressView() }
        }
        .onAppear {
            guard session == nil else { return }
            let store = try! AiteStore()
            var state = AiteData(goals: goalsService.getAllGoals(), items: savingsService.getSavingItems(),
                                 start: savingsService.getSavingsStartDate())
            if ProcessInfo.processInfo.arguments.contains("-testPond") {
                let balance = SavingsViewModel(state, at: Date())
                let rows = GoalRowModel.rows(state.goals, savings: balance, now: balance.balanceDate)
                state.garden = GardenCollection(rows.map(\.gardenEntry), legacyOrder: Data()).snapshot
            }
            try! store.commit(state, journal: Journal())
            let fixture = try! AiteSession(store: store)
            fixture.didCommit = { try! goalsService.saveGoals(store.data.goals) }
            session = fixture
        }
    }
}
#endif

struct ScreenHeader<Action: View>: View {
    let title: Text
    let action: Action

    init(_ title: Text, @ViewBuilder action: () -> Action) {
        self.title = title
        self.action = action()
    }

    var body: some View {
        HStack {
            title
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer()
            action
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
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
