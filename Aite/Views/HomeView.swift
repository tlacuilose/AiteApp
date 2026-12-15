import SwiftUI

private enum SavingsEditorDestination: Identifiable {
    case add
    case edit(SavingItem)

    var id: String {
        switch self {
        case .add: "add"
        case .edit(let item): item.id.uuidString
        }
    }

    var item: SavingItem? {
        if case .edit(let item) = self { return item }
        return nil
    }
}

struct HomeView: View {
    @StateObject private var goals: GoalsViewModel
    @StateObject private var savings: SavingsViewModel
    @StateObject private var savingsConfiguration: SavingsConfigurationViewModel
    @State private var editingGoals = false
    @State private var configuringSavings = false
    @State private var savingsEditor: SavingsEditorDestination?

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
            Group {
                if editingGoals {
                    GoalsForm()
                } else {
                    VStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Savings")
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
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(editingGoals ? "Done" : "Edit") {
                        if !editingGoals {
                            configuringSavings = false
                        } else {
                            savings.loadData()
                        }
                        editingGoals.toggle()
                    }
                }
            }
        }
        .sheet(item: $savingsEditor) { destination in
            SavingItemEditorView(item: destination.item) { description, amount in
                switch destination {
                case .add:
                    try savingsConfiguration.addSavingItem(
                        description: description, monthlyAmount: amount)
                case .edit(let item):
                    try savingsConfiguration.updateSavingItem(
                        id: item.id, description: description, monthlyAmount: amount)
                }
                savings.loadData()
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
                    onAddItem: { savingsEditor = .add },
                    onEditItem: { savingsEditor = .edit($0) }
                )
            }
            GoalsCollection()
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }
}

#Preview {
    HomeView()
}
