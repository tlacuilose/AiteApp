import SwiftUI
import CanopyKit

@main struct Desktop: App {
    @State private var confirmSync = false
    @State private var workspace = Workspace()

    var body: some Scene {
        Window("Aite", id: "main") {
            WorkspaceView(workspace: workspace)
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
        Settings {
            DesktopSettings(confirmSync: $confirmSync)
                .frame(width: 540, height: 540)
                .modifier(CloudAlerts(confirmSync: $confirmSync))
                .environment(workspace)
                .onAppear { workspace.settingsPresented = true }
                .onDisappear { workspace.settingsPresented = false; workspace.offerIfNeeded() }
        }
    }
}

struct AiteView: View {
    @State private var guide = false
    @State private var failure: String?
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    let session: AiteSession

    private func refresh() {
        do { try session.refresh() } catch { failure = error.localizedDescription }
    }

    var body: some View {
        let savings = session.savings
        let deadline = GoalRowModel.rows(session.goals, savings: savings, now: savings.balanceDate)
            .compactMap(\.pendingCompletion).min()
        let code = locale.currency?.identifier ?? "USD"
        var digits: Int32 = 2
        let _ = CFNumberFormatterGetDecimalInfoForCurrencyCode(code as CFString, &digits, nil)
        let next = phase == .active ? savings.nextUpdate(currencyUnit: pow(10, -Double(digits)), deadline: deadline) : nil
        HSplitView {
            SavingsSummaryView(elapsedTimeText: savings.elapsedTimeText, availableSavings: savings.availableSavings)
                .gardenExclusion()
                .padding(24)
                .frame(minWidth: 300, maxWidth: .infinity, maxHeight: .infinity)
                .gardenBackground { viewport in
                    GoalGarden(viewport: viewport, showingGuide: $guide)
                }
                .toolbar {
                    Button("Garden guide", systemImage: "info.circle") { guide = true }
                }
            DesktopGoals(session: session).frame(minWidth: 300, idealWidth: 390)
        }
        .environment(\.goalGarden, session.collection)
        .environment(session)
        .onChange(of: phase) { _, phase in
            if phase == .active { refresh() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
            refresh()
        }
        .task(id: next) {
            guard let next else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
                try Task.checkCancellation()
                try session.refresh()
            } catch is CancellationError {
            } catch { failure = error.localizedDescription }
        }
        .alert("Error", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("Ok", role: .cancel) {}
        } message: { Text(failure ?? "") }
    }
}
