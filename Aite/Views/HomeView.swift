import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var goals: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel
    @State private var editor: EditorDestination<Goal>?

    let openSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(Text("Savings")) {
                Button(action: openSettings) {
                    Image(systemName: "gearshape")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Settings")
            }

            SavingsSummaryView(
                elapsedTimeText: savings.elapsedTimeText,
                availableSavings: savings.availableSavings
            )

            List {
                GoalsSection(
                    onAddGoal: { editor = .add },
                    onEditGoal: { editor = .edit($0) }
                )
            }
            .listStyle(.insetGrouped)
            .refreshable {
                goals.loadData()
                savings.loadData()
            }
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
