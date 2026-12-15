import SwiftUI

struct GoalRow: View {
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

    private func statusLabel(_ status: GoalStatus) -> Text {
        switch status {
        case .inProgress: Text("In Progress")
        case .ready: Text("Ready")
        case .claimed: Text("Claimed")
        case .completed: Text("Completed")
        }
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
                    if let progressContext, let goalProgress, goalProgress.isFinite {
                        Gauge(value: goalProgress) {
                            if goalProgress == 1 {
                                Image(systemName: "checkmark")
                            } else {
                                Text("\(Int(goalProgress * 100))%")
                            }
                        }
                        .accessibilityLabel(statusLabel(goal.status(context: progressContext)))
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
                            Text("Set a savings start date")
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

            if let progressContext, goal.isClaimed || goal.canClaim(context: progressContext) {
                GoalClaimControl(isClaimed: goal.isClaimed) {
                    do {
                        if goal.isClaimed {
                            try vm.undoClaimGoal(goal)
                        } else {
                            try vm.claimGoal(goal, context: progressContext)
                        }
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
    let isClaimed: Bool
    let toggleClaim: () -> Void

    private var green: Color { Color(red: 0.03, green: 0.48, blue: 0.27) }

    @ViewBuilder
    private var surface: some View {
        if #available(iOS 26, *) {
            let tint = isClaimed ? green : Color.gray.opacity(0.16)
            Color.clear.glassEffect(.regular.tint(tint).interactive(), in: .capsule)
        } else {
            Capsule().fill(isClaimed ? AnyShapeStyle(green) : AnyShapeStyle(.thinMaterial))
                .overlay(Capsule().strokeBorder(.white.opacity(0.35)))
        }
    }

    var body: some View {
        let pop = isClaimed && !reduceMotion
        let jiggle = !isClaimed && !reduceMotion

        Button(action: toggleClaim) {
            HStack(spacing: 5) {
                if isClaimed {
                    Image(systemName: "arrow.uturn.backward")
                        .accessibilityHidden(true)
                    Text("Claimed")
                } else {
                    Text("Claim")
                }
            }
            .foregroundStyle(isClaimed ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background { surface }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isClaimed ? Text("Undo Claim") : Text("Claim"))
        .font(.subheadline.weight(.semibold))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: isClaimed)
        .keyframeAnimator(initialValue: 1.0, trigger: isClaimed) { content, scale in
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
        GoalRow(
            goal: Goal(name: "Some goal", target: .money(100)),
            progressContext: .money(availableSavings: 20), onEdit: {}
        )
        .environmentObject(GoalsViewModel(goalsService: FakeGoalsServiceForUI()))
    }
}
