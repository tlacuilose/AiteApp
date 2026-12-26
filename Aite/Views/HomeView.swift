import CanopyKit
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
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let half = (proxy.size.height + insets.top + insets.bottom) / 2
            VStack(spacing: 0) {
                garden(plants)
                    .frame(height: half)
                    .overlay(alignment: .topTrailing) {
                        settingsButton
                            .padding(.top, insets.top + 6)
                            .padding(.trailing, 20)
                    }

                goalsPanel(plants)
                    .padding(.horizontal, 14)
                    .padding(.bottom, max(12, insets.bottom))
                    .frame(height: half)
            }
            .offset(y: -insets.top)
        }
        .background(
            TimelineView(.everyMinute) { frame in
                let ground = GardenView.foregroundColor(at: frame.date)
                LinearGradient(colors: [ground, ground, Color(red: 0.16, green: 0.33, blue: 0.24)],
                               startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
        )
        .overlay {
            if let lift {
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    GoalRow(item: lift.item, onEdit: {})
                        .padding(.leading, lift.item.goal.follows == nil ? 0 : 24)
                        .padding(.horizontal, 16)
                        .frame(width: lift.bounds.width, height: lift.bounds.height)
                        .background(lift.item.rowBackground)
                        .background(.regularMaterial)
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

    private func garden(_ plants: [GoalPlant]) -> some View {
        GoalGarden(plants)
            .overlay {
                ZStack {
                    TimelineView(.everyMinute) { frame in
                        let ground = GardenView.foregroundColor(at: frame.date)
                        LinearGradient(
                            stops: [.init(color: .clear, location: 0.88), .init(color: ground, location: 1)],
                            startPoint: .top, endPoint: .bottom
                        )
                    }
                    EllipticalGradient(
                        colors: [Color(red: 0.03, green: 0.16, blue: 0.14).opacity(0.34), .clear],
                        startRadiusFraction: 0.16, endRadiusFraction: 0.55
                    )
                    SavingsSummaryView(
                        elapsedTimeText: savings.elapsedTimeText,
                        availableSavings: savings.availableSavings
                    )
                    .padding(.horizontal, 24)
                }
                .allowsHitTesting(false)
            }
    }

    @ViewBuilder
    private var settingsButton: some View {
        if #available(iOS 26, *) {
            Button("Settings", systemImage: "gearshape", action: openSettings)
                .labelStyle(.iconOnly)
                .font(.title2)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        } else {
            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .gardenGlass(in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }

    private func goalsPanel(_ plants: [GoalPlant]) -> some View {
        VStack(spacing: 0) {
            ScreenHeader(Text("Goals")) {
                Button { editor = .add } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add Goal")
            }
            List {
                GoalsSection(
                    plants: plants,
                    onEditGoal: { editor = .edit($0) },
                    lift: $lift
                )
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDisabled(lift != nil)
            .refreshable {
                goals.loadData()
                savings.loadData()
            }
        }
        .gardenGlass(in: RoundedRectangle(cornerRadius: 32, style: .continuous))
    }
}

private extension View {
    func gardenGlass(in shape: some InsettableShape) -> some View {
        clipShape(shape)
            .background {
                if #available(iOS 26, *) {
                    Color.clear.glassEffect(.regular, in: shape)
                } else {
                    shape.fill(.ultraThinMaterial)
                        .overlay(shape.strokeBorder(.white.opacity(0.3), lineWidth: 1))
                }
            }
    }
}

#Preview {
    AiteView()
}
