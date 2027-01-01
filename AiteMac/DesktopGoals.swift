import SwiftUI

struct DesktopGoals: View {
    let session: AiteSession
    @State private var editor: EditorDestination<Goal>?
    @State private var deletion: Goal?
    @State private var error: String?
    @Environment(Workspace.self) private var workspace

    @State private var order = GoalOrder.earliest
    @State private var visibility = GoalVisibility()
    @State private var selection: UUID?

    private var canMove: Bool { order == .custom && !visibility.inProgressOnly }

    private func move(_ offsets: IndexSet, to end: Int, displayed goals: [Goal]) {
        guard goals == session.goals else { return }
        guard canMove, offsets.count == 1, let index = offsets.first,
              goals.indices.contains(index), end != index, end != index + 1,
              (0...goals.count).contains(end) else { return }
        let target: GoalPlacement = end > index
            ? .afterGroup(goals[end - 1].id) : .beforeGroup(goals[end].id)
        do { try session.replaceGoals(goals.placing(goals[index], at: target)) }
        catch { self.error = error.localizedDescription }
    }

    var body: some View {
        let now = session.savings.balanceDate
        let all = GoalRowModel.rows(session.goals, savings: session.savings, now: now)
        let rows = order.ordered(all, now: now).filter(visibility.includes)
        let displayed = rows.map(\.goal)
        let links = GoalLinks(display: displayed, goals: session.goals)
        List(selection: $selection) {
            ForEach(rows) { row in
                GoalRow(item: row, separatedParent: links.separated[row.id]) {
                    editor = .edit(row.goal)
                }
                .padding(.leading, !links.followers.contains(row.id) ? 0 : GoalRowLayout.followerIndent)
                .padding(.vertical, 6)
                .background { row.rowBackground }
                .contextMenu {
                    Button("Edit Goal") { editor = .edit(row.goal) }
                    Button("Delete", role: .destructive) { deletion = row.goal }
                }
                .moveDisabled(!canMove)
            }
            .onMove { move($0, to: $1, displayed: displayed) }
        }
        .id(canMove ? displayed.map(\.id) : [])
        .safeAreaInset(edge: .top, spacing: 0) { AllocationBanner() }
        .accessibilityLabel("Goals")
        .focusedSceneValue(\.newGoal, $editor)
        .onKeyPress(.return) {
            guard let goal = rows.first(where: { $0.id == selection })?.goal else { return .ignored }
            editor = .edit(goal)
            return .handled
        }
        .onDeleteCommand { deletion = rows.first { $0.id == selection }?.goal }
        .overlay {
            if rows.isEmpty {
                Text(session.goals.isEmpty ? "No goals yet" : "No goals in progress. Turn off In Progress Only to see all goals." as LocalizedStringKey)
                    .multilineTextAlignment(.center).foregroundStyle(.secondary).padding()
            }
        }
        .toolbar {
            Button("Add Goal", systemImage: "plus") { editor = .add }
                .help("Add Goal")
            Menu("Sort and filter goals", systemImage: order.icon) {
                Picker("Sort and filter goals", selection: $order) {
                    ForEach(GoalOrder.allCases, id: \.self) { value in
                        Label(value.title, systemImage: value.icon).tag(value)
                    }
                }
                .pickerStyle(.inline)
                Toggle("In Progress Only", isOn: $visibility.inProgressOnly)
                Text("Drag in Custom with the filter off.")
            }
            .accessibilityLabel("Sort and filter goals")
            .help("Sort and filter goals")
            SettingsLink { Label("Settings", systemImage: "gearshape") }
                .help("Settings")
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
