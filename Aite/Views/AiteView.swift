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
            .sheet(isPresented: $showingSettings, onDismiss: { workspace.finishEditing(); refresh(); workspace.offerIfNeeded() }) {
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
                                 start: savingsService.getSavingsStartDate(),
                                 currencyCode: Locale.current.currency?.identifier)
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
