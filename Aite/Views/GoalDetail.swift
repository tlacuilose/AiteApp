import SwiftUI

struct GoalDetail: View {
    @EnvironmentObject private var vm: GoalsViewModel

    let goal: Goal
    let progressContext: GoalProgressContext?
    let onEdit: () -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    private var resolvedTarget: ResolvedGoalTarget? {
        progressContext.flatMap { goal.resolvedTarget(context: $0) }
    }

    private var goalProgress: Double? {
        progressContext.flatMap { goal.progress(context: $0) }
    }

    private var gradient: Gradient {
        switch goal.target {
        case .money: Gradient(colors: [.green, .yellow, .red])
        case .timeframe: Gradient(colors: [.blue, .pink, .purple])
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onEdit) {
                HStack(spacing: 8) {
                    if let goalProgress, goalProgress.isFinite {
                        Gauge(value: goalProgress) {
                            if goalProgress == 1 {
                                Image(systemName: "checkmark")
                            } else {
                                Text("\(Int(goalProgress * 100))%")
                            }
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(gradient)
                        .scaleEffect(0.7)
                        .fixedSize()
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(goal.name)
                            .font(.headline)

                        switch (goal.target, resolvedTarget) {
                        case (.money(let amount), _):
                            HStack(spacing: 8) {
                                Text(amount, format: .currency(
                                    code: Locale.current.currency?.identifier ?? "USD"))
                                if goal.isCredit {
                                    Text("Credit")
                                        .fontWeight(.semibold)
                                }
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        case (.timeframe, .timeframe(let date)):
                            Text(date.formatted())
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        case (.timeframe, _):
                            Text("Please add a start date")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit Goal")

            if case .money = goal.target,
               !goal.isCredit,
               let goalProgress,
               goal.isRedeemed || goalProgress == 1,
               let progressContext {
                Toggle("Redeemed", isOn: Binding(
                    get: { goal.isRedeemed },
                    set: { redeemed in
                        do {
                            try vm.setRedeemedGoal(
                                goal: goal, context: progressContext, redeemed: redeemed)
                        } catch {
                            errorMessage = error.localizedDescription
                            showingError = true
                        }
                    }
                ))
                .labelsHidden()
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }
}

#Preview {
    List {
        GoalDetail(
            goal: Goal(name: "Some goal", target: .money(100)),
            progressContext: .money(availableSavings: 20), onEdit: {}
        )
        .environmentObject(GoalsViewModel(goalsService: FakeGoalsServiceForUI()))
    }
}
