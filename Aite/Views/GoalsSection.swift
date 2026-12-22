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

    var body: some View {
        Section {
            if plants.isEmpty {
                Text("No goals yet")
                    .foregroundStyle(.secondary)
            }

            ForEach(plants) { item in
                let goal = item.goal
                GoalRow(
                    item: item,
                    onEdit: { onEditGoal(goal) }
                )
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) {
                        perform { try vm.removeGoal(goal) }
                    }
                    if goal.isClaimed {
                        Button("Undo Claim") {
                            perform {
                                try vm.undoClaimGoal(goal)
                            }
                        }
                        .tint(.blue)
                    }
                }
            }
            .onMove { from, to in
                perform { try vm.moveGoals(from: from, to: to) }
            }
        } header: {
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
