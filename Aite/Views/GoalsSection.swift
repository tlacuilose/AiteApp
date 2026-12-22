import SwiftUI

struct GoalsSection: View {
    @EnvironmentObject private var vm: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel

    @Environment(\.scenePhase) private var scenePhase

    private var pendingCredits: [Goal] {
        vm.goals.filter { $0.isCredit && !$0.isClaimed }
    }

    let plants: [GoalPlant]
    let onAddGoal: () -> Void
    let onEditGoal: (Goal) -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    @Binding var lift: GoalLift?
    @State private var frames: [UUID: CGRect] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var displayedRows: [GoalPlant] {
        guard let lift, let placement = lift.placement else { return plants }
        // Highlight a parent in place. Only reordering opens a new gap.
        if case .follows = placement { return plants }
        guard let reordered = try? vm.goals.placing(lift.item.goal, at: placement) else { return plants }
        let rows = Dictionary(uniqueKeysWithValues: plants.map { ($0.id, $0) })
        return reordered.compactMap { rows[$0.id] }
    }

    private var header: some View {
        HStack {
            Text("Goals")
            Spacer()
            Button(action: onAddGoal) {
                Image(systemName: "plus.circle.fill")
            }
            .accessibilityLabel("Add Goal")
            .textCase(nil)
        }
    }

    var body: some View {
        Section {
            if plants.isEmpty {
                Text("No goals yet").foregroundStyle(.secondary)
            }
            ForEach(displayedRows) { item in
                row(item)
            }
        } header: { header }
        .sensoryFeedback(.impact(weight: .light), trigger: lift != nil) { _, lifted in lifted }
        .onChange(of: pendingCredits, initial: true) { _, _ in
            claimCoveredCredits()
        }
        .onChange(of: savings.availableSavings) { _, _ in
            claimCoveredCredits()
        }
        .task(id: scenePhase == .active && !pendingCredits.isEmpty && savings.monthlySavings > 0) {
            guard scenePhase == .active else { return }
            while !pendingCredits.isEmpty && savings.monthlySavings > 0 && !Task.isCancelled {
                savings.loadData()
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }

    private func row(_ item: GoalPlant) -> some View {
        let goal = item.goal
        let lifted = lift?.item.id == goal.id
        let parent = lift?.placement == .follows(goal.id)
        return GoalRow(item: item, onEdit: { onEditGoal(goal) })
            .padding(.leading, goal.follows == nil ? 0 : 24)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .disabled(lifted)
            .opacity(lifted ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                frames[goal.id] = $0
            }
            .onDisappear { frames.removeValue(forKey: goal.id) }
            .contentShape(Rectangle())
            .simultaneousGesture(GoalDrag { drag in
                if lift == nil, let bounds = frames[goal.id] {
                    lift = GoalLift(item: item, bounds: bounds, frames: frames)
                }
                guard let lift, lift.item.id == goal.id else { return }
                lift.update(drag, goals: vm.goals, animation: reduceMotion ? nil : .easeOut(duration: 0.16))
            } ended: {
                guard lift?.item.id == goal.id else { return }
                defer { lift = nil }
                guard let placement = lift?.placement,
                      let current = vm.goals.first(where: { $0.id == goal.id }) else { return }
                perform {
                    try vm.replaceGoals(vm.goals.placing(current, at: placement))
                }
            })
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                if !lifted {
                    Button("Delete", role: .destructive) {
                        perform { try vm.removeGoal(goal) }
                    }
                    if goal.isClaimed {
                        Button("Undo Claim") {
                            perform { try vm.undoClaimGoal(goal) }
                        }
                        .tint(.blue)
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(
                item.rowBackground
                    .overlay { if parent { Color.primary.opacity(0.12) } }
                    .opacity(lifted ? 0 : 1)
            )
            .listRowSeparator(lifted ? .hidden : .automatic)
    }

    private func claimCoveredCredits() {
        guard savings.savingsStartDate != nil, !pendingCredits.isEmpty else { return }
        perform { try vm.autoClaimCredits(availableSavings: savings.availableSavings) }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}

#Preview {
    AiteView()
}
