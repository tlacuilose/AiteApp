import SwiftUI
import CanopyKit

struct AiteView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingSettings = false
    @State private var failure: String?
    let session: AiteSession

    var body: some View {
        HomeView(openSettings: { showingSettings = true })
            .environment(session)
            .sheet(isPresented: $showingSettings, onDismiss: refresh) {
                SettingsView(configuration: session, onDone: { showingSettings = false })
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
    @State private var session: AiteSession?
    @State private var failed = false

    var body: some View {
        Group {
            if let session { AiteView(session: session) }
            else if failed { ContentUnavailableView("Error", systemImage: "externaldrive.badge.exclamationmark") }
            else { ProgressView() }
        }
        .task {
            guard session == nil else { return }
            do {
                let directory = URL.applicationSupportDirectory
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let store = try AiteStore(url: directory.appending(path: "Aite.store"))
                session = try AiteSession(store: store)
            } catch { failed = true }
        }
    }
}

#if DEBUG
struct FixtureView: View {
    @State private var session: AiteSession?
    let goalsService: GoalsServiceProtocol
    let savingsService: SavingsServiceProtocol

    var body: some View {
        Group {
            if let session { AiteView(session: session) } else { ProgressView() }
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
