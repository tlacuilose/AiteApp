import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var goals: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var lift: GoalLift?
    @State private var editor: EditorDestination<Goal>?

    let openSettings: () -> Void

    var body: some View {
        let plants = GoalPlant.rows(goals.goals, savings: savings, now: Date())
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
                        onEditGoal: { editor = .edit($0) },
                        lift: $lift
                    )
                }
                .listStyle(.insetGrouped)
                .scrollDisabled(lift != nil)
                .contentMargins(.top, 8, for: .scrollContent)
                .refreshable {
                    goals.loadData()
                    savings.loadData()
                }
            }
        }
        .overlay {
            if let lift {
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    GoalRow(item: lift.item, onEdit: {})
                        .padding(.leading, lift.item.goal.follows == nil ? 0 : 24)
                        .padding(.horizontal, 16)
                        .frame(width: lift.bounds.width, height: lift.bounds.height)
                        .background(lift.item.rowBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.24), radius: 13, y: 5)
                        .opacity(0.82)
                        .position(x: lift.center.x - frame.minX, y: lift.center.y - frame.minY)
                        .transaction { $0.animation = nil }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { savings.loadData() } else { lift = nil }
        }
        .task(id: nextCompletion) {
            guard let nextCompletion else { return }
            // Wake only at the next deadline. Reloading updates the balance and goal dates together.
            let delay = max(0, nextCompletion.timeIntervalSinceNow)
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            savings.loadData()
        }
        .sheet(item: $editor) { destination in
            GoalEditorView(goal: destination.item, goals: goals.goals) { goal, detachHead in
                switch destination {
                case .add: try goals.addGoal(goal)
                case .edit: try goals.updateGoal(goal, detachHead: detachHead)
                }
            }
        }
    }
}

#Preview {
    AiteView()
}
