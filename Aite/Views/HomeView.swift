import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var goals: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var editor: EditorDestination<Goal>?

    let openSettings: () -> Void

    var body: some View {
        let now = Date()
        let plants = goals.goals.map {
            GoalPlant(goal: $0, availableSavings: savings.availableSavings,
                      startDate: savings.savingsStartDate, now: now,
                      estimatedCompletionDate: savings.estimatedCompletionDate(for: $0))
        }
        let nextCompletion = plants.compactMap(\.pendingCompletion).min()
        VStack(spacing: 0) {
            ScreenHeader(Text("Savings")) {
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Settings")
            }

            GeometryReader { proxy in
                let side = max(0, min(proxy.size.width - 40, proxy.size.height * 0.48))
                List {
                    VStack(spacing: 12) {
                        GoalGarden(plants)
                            .frame(width: side, height: side)
                        SavingsSummaryView(
                            elapsedTimeText: savings.elapsedTimeText,
                            availableSavings: savings.availableSavings
                        )
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                    GoalsSection(
                        plants: plants,
                        onAddGoal: { editor = .add },
                        onEditGoal: { editor = .edit($0) }
                    )
                }
                .listStyle(.insetGrouped)
                .contentMargins(.top, 8, for: .scrollContent)
                .refreshable {
                    goals.loadData()
                    savings.loadData()
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { savings.loadData() }
        }
        .task(id: nextCompletion) {
            guard let nextCompletion else { return }
            // Wake only at the next deadline. Reloading updates the balance and goal dates together.
            let delay = max(0, nextCompletion.timeIntervalSinceNow)
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            savings.loadData()
        }
        .sheet(item: $editor) { destination in
            GoalEditorView(goal: destination.item) { goal in
                switch destination {
                case .add: try goals.addGoal(goal)
                case .edit: try goals.updateGoal(goal)
                }
            }
        }
    }
}

#Preview {
    AiteView()
}
