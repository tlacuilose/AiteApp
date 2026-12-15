import SwiftUI

struct GoalsCollection: View {
    @EnvironmentObject private var vm: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel

    @Environment(\.scenePhase) private var scenePhase

    private var pendingCredits: [Goal] {
        vm.goals.filter { $0.isCredit && !$0.isRedeemed }
    }

    let onAddGoal: () -> Void
    let onEditGoal: (Goal) -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    var body: some View {
        Section {
            if vm.goals.isEmpty {
                Text("No goals yet")
                    .foregroundStyle(.secondary)
            }

            ForEach(vm.goals) { goal in
                GoalDetail(
                    goal: goal,
                    progressContext: progressContext(for: goal),
                    onEdit: { onEditGoal(goal) }
                )
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) {
                        perform { try vm.removeGoal(goal) }
                    }
                    if goal.isRedeemed, let context = progressContext(for: goal) {
                        Button("Undo Claim") {
                            perform {
                                try vm.setRedeemedGoal(goal: goal, context: context, redeemed: false)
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

    private func progressContext(for goal: Goal) -> GoalProgressContext? {
        switch goal.target {
        case .money:
            .money(availableSavings: savings.availableSavings)
        case .timeframe:
            savings.savingsStartDate.map { .timeframe(startDate: $0, currentDate: Date()) }
        }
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
    let goalsService = FakeGoalsServiceForUI()
    List {
        GoalsCollection(onAddGoal: {}, onEditGoal: { _ in })
            .environmentObject(GoalsViewModel(goalsService: goalsService))
            .environmentObject(SavingsViewModel(
                savingsService: FakeSavingsServiceForUI(savingsStartDate: Date()),
                goalsService: goalsService))
    }
}
