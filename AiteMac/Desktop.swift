import SwiftUI
import CanopyKit
import CloudKit
import OSLog

@MainActor final class DesktopDelegate: NSObject, NSApplicationDelegate {
    let workspace = Workspace()
    private let logger = Logger(subsystem: "mx.andar.Aite", category: "CloudDelivery")

    func applicationDidChangeOcclusionState(_ notification: Notification) {
        workspace.desktopVisibilityChanged()
    }

    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        guard let change = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKDatabaseNotification,
              change.containerIdentifier == "iCloud.mx.andar.Aite", change.databaseScope == .private else { return }
        workspace.desktopPush()
    }

    func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        logger.error("Remote notification registration failed, code \((error as NSError).code, privacy: .public)")
    }

    func application(_ application: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        logger.debug("Remote notification registration succeeded")
    }
}

@main struct Desktop: App {
    @State private var confirmSync = false
    @NSApplicationDelegateAdaptor(DesktopDelegate.self) private var delegate
    private var workspace: Workspace { delegate.workspace }

    var body: some Scene {
        Window(Text(verbatim: "Aite"), id: "main") {
            WorkspaceView(workspace: workspace)
                .defaultAppStorage(workspace.defaults)
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 1024, height: 700)
        .commands { DesktopCommands(workspace: workspace) }
        Settings {
            DesktopSettings(confirmSync: $confirmSync)
                .defaultAppStorage(workspace.defaults)
                .frame(width: 540, height: 540)
                .modifier(CloudAlerts(confirmSync: $confirmSync))
                .environment(workspace)
                .onAppear { workspace.settingsPresented = true }
                .onDisappear { workspace.finishEditing(); workspace.settingsPresented = false; workspace.offerIfNeeded() }
        }
    }
}

struct AiteView: View {
    @Environment(Workspace.self) private var workspace
    @State private var guide = false
    @State private var failure: String?
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    let session: AiteSession

    private static func unit(for code: String) -> Double {
        var digits: Int32 = 2
        CFNumberFormatterGetDecimalInfoForCurrencyCode(code as CFString, &digits, nil)
        return pow(10, -Double(digits))
    }

    private func refresh() {
        do { try session.refresh() } catch { failure = error.localizedDescription }
    }

    var body: some View {
        let savings = session.savings
        let deadline = GoalRowModel.rows(session.goals, savings: savings, now: savings.balanceDate)
            .compactMap(\.pendingCompletion).min()
        let code = locale.currency?.identifier ?? "USD"
        let next = phase == .active ? savings.nextUpdate(currencyUnit: Self.unit(for: code), deadline: deadline) : nil
        HSplitView {
            SavingsSummaryView(elapsedTimeText: savings.elapsedTimeText, availableSavings: savings.availableSavings, data: session.data)
                .background {
                    EllipticalGradient(colors: [.black.opacity(0.40), .clear],
                                       startRadiusFraction: 0.12, endRadiusFraction: 0.6)
                        .scaleEffect(1.6)
                }
                .gardenExclusion()
                .padding(24)
                .frame(minWidth: 300, maxWidth: .infinity, maxHeight: .infinity)
                .gardenBackground { viewport in
                    GoalGarden(viewport: viewport, showingGuide: $guide)
                }
                .toolbar {
                    Button("Garden guide", systemImage: "info.circle") { guide = true }
                        .help("Garden guide")
                }
            DesktopGoals(session: session).frame(minWidth: 300, idealWidth: 390)
        }
        .environment(\.goalGarden, session.collection)
        .environment(session)
        .focusedSceneValue(\.showGuide, $guide)
        .onChange(of: phase) { _, phase in
            if phase == .active { refresh() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
            refresh()
            if phase == .active { Task { await workspace.resolve() } }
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
