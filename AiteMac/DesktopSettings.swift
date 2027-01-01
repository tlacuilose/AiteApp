import SwiftUI

struct DesktopSettings: View {
    @Environment(\.locale) private var locale
    @Environment(Workspace.self) private var workspace
    @Binding var confirmSync: Bool
    @AppStorage(GoalWater.preferenceKey) private var water = GoalWater.enabledByDefault

    var body: some View {
        TabView {
            Group {
                if let session = workspace.session {
                    DesktopSavings(session: session)
                        .environment(\.locale, session.data.displayLocale(locale))
                        .environment(session)
                        .id(ObjectIdentifier(session))
                } else if workspace.failed {
                    Button("Retry") { Task { await workspace.resolve() } }
                } else { ProgressView() }
            }
            .tabItem { Label("Savings", systemImage: "banknote") }

            Form {
                CloudControls(confirmSync: $confirmSync)
                Section("Effects") {
                    Toggle("Water Effect", isOn: $water)
                }
                SupportSection()
            }
            .formStyle(.grouped)
            .tabItem { Label("Settings", systemImage: "gearshape") }

            PrivacyView()
                .textSelection(.enabled)
                .tabItem { Label("Privacy Policy", systemImage: "hand.raised") }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            workspace.finishEditing()
        }
        .task { if workspace.session == nil { await workspace.resolve() } }
    }
}

private struct DesktopSavings: View {
    let session: AiteSession
    @State private var editor: EditorDestination<SavingItem>?

    var body: some View {
        Form {
            SavingsConfigurationView(vm: session, onAddItem: { editor = .add },
                                     onEditItem: { editor = .edit($0) })
        }
        .formStyle(.grouped)
        .sheet(item: $editor) { destination in
            SavingItemEditorView(item: destination.item) { name, amount in
                if let original = destination.item {
                    try session.updateSavingItem(original: original, description: name, monthlyAmount: amount)
                } else {
                    try session.addSavingItem(description: name, monthlyAmount: amount)
                }
            }
            .formStyle(.grouped)
            .frame(width: 460, height: 480)
        }
    }
}
