import SwiftUI

struct DesktopGoals: View {
    let session: AiteSession
    @State private var editor: EditorDestination<Goal>?
    @State private var deletion: Goal?
    @State private var error: String?
    @Environment(Workspace.self) private var workspace

    var body: some View {
        List(session.goals) { goal in
            Button(goal.name) { editor = .edit(goal) }
                .contextMenu {
                    Button("Delete", role: .destructive) { deletion = goal }
                }
        }
        .overlay {
            if session.goals.isEmpty { Text("No goals yet").foregroundStyle(.secondary) }
        }
        .toolbar {
            Button("Add Goal", systemImage: "plus") { editor = .add }
                .keyboardShortcut("n")
            SettingsLink { Label("Settings", systemImage: "gearshape") }
        }
        .sheet(item: $editor, onDismiss: { workspace.offerIfNeeded() }) { destination in
            GoalEditorView(goal: destination.item, goals: session.goals) { draft, detach in
                if let original = destination.item {
                    try session.updateGoal(draft, original: original, detachHead: detach)
                } else {
                    try session.addGoal(draft)
                }
            }
            .formStyle(.grouped)
            .frame(width: 460, height: 540)
        }
        .confirmationDialog("Delete", isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }), presenting: deletion) { goal in
            Button("Delete", role: .destructive) {
                do { try session.removeGoal(goal) } catch { self.error = error.localizedDescription }
            }
        } message: { goal in Text(verbatim: goal.name) }
        .alert("Error", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("Ok", role: .cancel) {}
        } message: { Text(error ?? "") }
    }
}
