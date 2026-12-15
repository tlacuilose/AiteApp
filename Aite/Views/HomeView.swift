import SwiftUI

private enum EditorDestination: Identifiable {
    case addSavingItem
    case editSavingItem(SavingItem)
    case addGoal
    case editGoal(Goal)

    var id: String {
        switch self {
        case .addSavingItem: "add-saving-item"
        case .editSavingItem(let item): "saving-item-\(item.id)"
        case .addGoal: "add-goal"
        case .editGoal(let goal): "goal-\(goal.id)"
        }
    }
}

struct HomeView: View {
    @StateObject private var goals: GoalsViewModel
    @StateObject private var savings: SavingsViewModel
    @StateObject private var savingsConfiguration: SavingsConfigurationViewModel
    @State private var configuringSavings = false
    @State private var editor: EditorDestination?

    init(
        goalsService: GoalsServiceProtocol = GoalsService.shared,
        savingsService: SavingsServiceProtocol = SavingsService.shared
    ) {
        let savingsViewModel = SavingsViewModel(
            savingsService: savingsService, goalsService: goalsService)
        _savings = StateObject(wrappedValue: savingsViewModel)
        _goals = StateObject(wrappedValue: GoalsViewModel(
            goalsService: goalsService,
            onGoalsChanged: { [weak savingsViewModel] in savingsViewModel?.loadData() }
        ))
        _savingsConfiguration = StateObject(
            wrappedValue: SavingsConfigurationViewModel(savingsService: savingsService))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Available Savings")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    if !configuringSavings {
                                        savingsConfiguration.loadData()
                                    }
                                    configuringSavings.toggle()
                                } label: {
                                    if configuringSavings {
                                        Text("Done")
                                    } else {
                                        Image(systemName: "gearshape")
                                            .accessibilityLabel("Configure Savings")
                                    }
                                }
                            }

                            if !configuringSavings {
                                SavingsSummaryView(
                                    elapsedTimeText: savings.elapsedTimeText,
                                    availableSavings: savings.availableSavings
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        .padding(.bottom, 12)

                        if configuringSavings {
                            homeList
                        } else {
                            homeList.refreshable {
                                goals.loadData()
                                savings.loadData()
                                savingsConfiguration.loadData()
                            }
                        }
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        }
        .sheet(item: $editor) { destination in
            switch destination {
            case .addSavingItem, .editSavingItem:
                SavingItemEditorView(item: destination.savingItem) { description, amount in
                    switch destination {
                    case .addSavingItem:
                        try savingsConfiguration.addSavingItem(
                            description: description, monthlyAmount: amount)
                    case .editSavingItem(let item):
                        try savingsConfiguration.updateSavingItem(
                            id: item.id, description: description, monthlyAmount: amount)
                    default: break
                    }
                    savings.loadData()
                }
            case .addGoal, .editGoal:
                GoalEditorView(goal: destination.goal) { goal in
                    switch destination {
                    case .addGoal: try goals.addGoal(goal)
                    case .editGoal: try goals.updateGoal(goal)
                    default: break
                    }
                }
            }
        }
        .environmentObject(goals)
        .environmentObject(savings)
    }

    private var homeList: some View {
        List {
            if configuringSavings {
                SavingsConfigurationView(
                    vm: savingsConfiguration,
                    onUpdate: { savings.loadData() },
                    onAddItem: { editor = .addSavingItem },
                    onEditItem: { editor = .editSavingItem($0) }
                )
            }
            GoalsSection(
                onAddGoal: { editor = .addGoal },
                onEditGoal: { editor = .editGoal($0) }
            )
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }
}

private extension EditorDestination {
    var savingItem: SavingItem? {
        if case .editSavingItem(let item) = self { return item }
        return nil
    }

    var goal: Goal? {
        if case .editGoal(let goal) = self { return goal }
        return nil
    }
}

#Preview {
    HomeView()
}
