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

            if let progressContext, goal.isRedeemed || goal.canClaim(context: progressContext) {
                GoalClaimControl(claimed: goal.isRedeemed) {
                    do {
                        try vm.setRedeemedGoal(goal: goal, context: progressContext, redeemed: !goal.isRedeemed)
                    } catch {
                        errorMessage = error.localizedDescription
                        showingError = true
                    }
                }
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("Ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? String(localized: "Unknown error"))
        }
    }
}

private struct GoalClaimControl: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let claimed: Bool
    let toggleClaim: () -> Void

    private var green: Color { Color(red: 0.03, green: 0.48, blue: 0.27) }

    @ViewBuilder
    private var surface: some View {
        if #available(iOS 26, *) {
            let tint = claimed ? green : Color.gray.opacity(0.16)
            Color.clear.glassEffect(.regular.tint(tint).interactive(), in: .capsule)
        } else {
            Capsule().fill(claimed ? AnyShapeStyle(green) : AnyShapeStyle(.thinMaterial))
                .overlay(Capsule().strokeBorder(.white.opacity(0.35)))
        }
    }

    var body: some View {
        let pop = claimed && !reduceMotion
        let jiggle = !claimed && !reduceMotion

        Button(action: toggleClaim) {
            HStack(spacing: 5) {
                if claimed {
                    Image(systemName: "arrow.uturn.backward")
                        .accessibilityHidden(true)
                    Text("Claimed")
                } else {
                    Text("Claim")
                }
            }
            .foregroundStyle(claimed ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background { surface }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(claimed ? Text("Undo Claim") : Text("Claim"))
        .font(.subheadline.weight(.semibold))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: claimed)
        .keyframeAnimator(initialValue: 1.0, trigger: claimed) { content, scale in
            content.scaleEffect(pop ? scale : 1)
        } keyframes: { _ in
            CubicKeyframe(1.09, duration: 0.15)
            CubicKeyframe(0.98, duration: 0.12)
            CubicKeyframe(1.0, duration: 0.13)
        }
        .keyframeAnimator(initialValue: 0.0, repeating: jiggle) { content, angle in
            content.rotationEffect(.degrees(jiggle ? angle : 0))
        } keyframes: { _ in
            LinearKeyframe(-3, duration: 0.09)
            LinearKeyframe(3, duration: 0.12)
            LinearKeyframe(-2, duration: 0.1)
            LinearKeyframe(0, duration: 0.09)
            LinearKeyframe(0, duration: 3.6)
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
