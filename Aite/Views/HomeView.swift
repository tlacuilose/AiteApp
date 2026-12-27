import CanopyKit
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var goals: GoalsViewModel
    @EnvironmentObject private var savings: SavingsViewModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @AppStorage("gardenCollection") private var snapshot: Data?
    @AppStorage("gardenPlantingOrder") private var legacyOrder = Data()
    @State private var lift: GoalLift?
    @State private var editor: EditorDestination<Goal>?

    @State private var showingGuide = false

    let openSettings: () -> Void

    var body: some View {
        let goalRows = GoalRowModel.rows(goals.goals, savings: savings, now: savings.balanceDate)
        let collection = GardenCollection(
            goalRows.map(\.gardenEntry), snapshot: snapshot, legacyOrder: legacyOrder)
        let nextCompletion = goalRows.compactMap(\.pendingCompletion).min()
        let nextUpdate = scenePhase == .active
            ? savings.nextUpdate(currencyUnit: currencyUnit, deadline: nextCompletion) : nil
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let half = (proxy.size.height + insets.top + insets.bottom) / 2
            VStack(spacing: 0) {
                garden
                    .frame(height: half)
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 10) {
                            gardenButton("Garden guide", icon: "info.circle") { showingGuide = true }
                            gardenButton("Settings", icon: "gearshape", action: openSettings)
                        }
                            .gardenExclusion()
                            .padding(.top, insets.top + 6)
                            .padding(.trailing, 20)
                    }
                    .gardenBackground { GoalGarden(viewport: $0, showingGuide: $showingGuide) }

                goalsPanel(goalRows)
                    .padding(.horizontal, 14)
                    .padding(.bottom, max(12, insets.bottom))
                    .frame(height: half)
            }
            .offset(y: -insets.top)
        }
        .background(
            GardenBlend(backgroundTo: Color(red: 0.16, green: 0.33, blue: 0.24))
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
        .environment(\.goalGarden, collection)
        .onChange(of: collection.snapshot, initial: true) { _, updated in
            if let updated, updated != snapshot { snapshot = updated }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { lift = nil }
        }
        .task(id: nextUpdate) {
            guard let nextUpdate else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, nextUpdate.timeIntervalSinceNow)))
                try Task.checkCancellation()
            } catch { return }
            savings.update(at: Date())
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

    private var currencyUnit: Double {
        let code = locale.currency?.identifier ?? "USD"
        var digits: Int32 = 2
        CFNumberFormatterGetDecimalInfoForCurrencyCode(code as CFString, &digits, nil)
        return pow(10.0, -Double(digits))
    }

    private var garden: some View {
        ZStack {
            EllipticalGradient(
                colors: [Color(red: 0.03, green: 0.16, blue: 0.14).opacity(0.34), .clear],
                startRadiusFraction: 0.16, endRadiusFraction: 0.55
            )
            SavingsSummaryView(
                elapsedTimeText: savings.elapsedTimeText,
                availableSavings: savings.availableSavings
            )
            .gardenExclusion()
            .padding(.horizontal, 24)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func gardenButton(_ title: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26, *) {
            Button(title, systemImage: icon, action: action)
                .labelStyle(.iconOnly)
                .font(.title2)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
        } else {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .gardenGlass(in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(title))
        }
    }

    private func goalsPanel(_ goalRows: [GoalRowModel]) -> some View {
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
                    goalRows: goalRows,
                    onEditGoal: { editor = .edit($0) },
                    lift: $lift
                )
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDisabled(lift != nil)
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
