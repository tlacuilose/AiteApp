import CanopyKit
import SwiftUI

extension GoalRowModel {
    fileprivate var progressTint: Color {
        switch goal.target {
        case .money: Color(red: 0.02, green: 0.78, blue: 0.64)
        case .timeframe: Color(red: 0.08, green: 0.58, blue: 1)
        }
    }

    @MainActor var rowBackground: some View {
        GoalProgressBackground(item: self)
    }
}

private struct GoalProgressBackground: View {
    @AppStorage(GoalWater.preferenceKey) private var goalWaterEnabled = GoalWater.enabledByDefault
    @Environment(\.colorScheme) private var scheme
    let item: GoalRowModel

    var body: some View {
        if goalWaterEnabled {
            Color.clear
        } else {
            GeometryReader { proxy in
                // Approximate the average tint through the frosted glass.
                item.progressTint.opacity(scheme == .dark ? 0.155 : 0.126)
                    .frame(width: proxy.size.width * item.progress)
            }
        }
    }
}

enum GoalRowLayout {
    static let tileSize: CGFloat = 48
    static let followerIndent = tileSize / 2 + 12
}

struct GoalRow: View {
    @Environment(AiteSession.self) private var vm

    @AppStorage(GoalWater.preferenceKey) private var goalWaterEnabled = GoalWater.enabledByDefault
    @Environment(\.goalGarden) private var collection
    let item: GoalRowModel
    private var goal: Goal { item.goal }
    private var progressContext: GoalProgressContext? { item.context }
    var separatedParent: String? = nil
    let onEdit: () -> Void

    @Environment(\.locale) private var locale
    @State private var errorMessage: String?
    @State private var showingError = false

    @ViewBuilder
    private var completionEstimate: some View {
        if let date = item.estimatedCompletionDate {
            Text("Estimated date · \(date.formatted(date: .abbreviated, time: .omitted))")
        } else if vm.savingsStartDate == nil {
            Text("Set a savings start date")
        } else if goal.isMoney && vm.monthlySavings == 0 {
            Text("Add a monthly amount to estimate a date.")
        } else {
            Text("Estimate unavailable")
        }
    }

    private func statusLabel(_ status: GoalStatus) -> Text {
        switch status {
        case .inProgress: Text("In progress")
        case .waiting: Text("Waiting")
        case .ready: Text("Ready to allocate")
        case .claimed: Text("Allocated")
        case .completed: Text("Completed")
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onEdit) {
                HStack(spacing: 8) {
                    collection.icon(for: item.id)
                        .frame(width: GoalRowLayout.tileSize, height: GoalRowLayout.tileSize)
                        .background {
                            if goalWaterEnabled {
                                GoalWater(progress: item.progress, tint: item.progressTint,
                                          achieved: item.isAchieved, id: item.id)
                            }
                        }
                        .overlay(alignment: .bottomTrailing) {
                            if item.isAchieved {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 13, weight: .bold))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Color(red: 0.03, green: 0.48, blue: 0.27))
                                    .background(.white, in: Circle())
                                    .offset(x: 3)
                            }
                        }
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(goal.name)
                            .font(.headline)

                        switch goal.target {
                        case .money(let amount):
                            Text(verbatim: PlanAmounts(vm.data, locale: locale).amount(amount))
                                .font(.subheadline)
                            if goal.isCredit {
                                (goal.isClaimed ? Text("Allocated automatically") : Text("Reserved · waiting for coverage"))
                                    .font(.caption.weight(.semibold))
                            } else if let progressContext, goal.canClaim(context: progressContext) {
                                Text("Ready to allocate").font(.caption).accessibilityHidden(true)
                            }
                            if let name = separatedParent {
                                Label("Follows \(name)", systemImage: "link")
                                    .font(.caption)
                            } else if let name = item.waitingFor, let progressContext,
                               goal.status(context: progressContext) == .waiting {
                                Label("First allocate to \(name)", systemImage: "lock.fill")
                                    .font(.caption)
                            }
                            if goal.showsEstimatedCompletionDate, let progressContext,
                               goal.status(context: progressContext) == .inProgress {
                                completionEstimate
                                    .font(.caption)
                            }
                        case .timeframe:
                            if let components = goal.target.timeframeComponents {
                                Text(Utils.durationString(components))
                                    .font(.subheadline)
                            }
                            if goal.showsEstimatedCompletionDate {
                                completionEstimate
                                    .font(.caption)
                            }
                        }
                    }

                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(progressContext.map {
                let status = statusLabel(goal.status(context: $0))
                let percent = Text("\(Int(item.progress * 100))%")
                let value = Text("\(status) \(percent)")
                let garden = Text("In the garden")
                return item.isAchieved ? Text("\(value), \(garden)") : value
            } ?? Text(""))
            .accessibilityHint(item.waitingFor.map { Text("Follows \($0)") } ?? Text("Edit Goal"))

            if let progressContext, goal.isClaimed || goal.canClaim(context: progressContext) {
                GoalClaimControl(goal: goal, format: PlanAmounts(vm.data, locale: locale)) {
                    do {
                        if goal.isClaimed {
                            try vm.undoClaimGoal(goal)
                        } else {
                            try vm.claimGoal(goal)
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
    private var isClaimed: Bool { goal.isClaimed }
    let goal: Goal
    let format: PlanAmounts
    let toggleClaim: () -> Void

    private var hint: Text {
        if isClaimed {
            return goal.isCredit ? Text("Undo also removes the reservation.") : Text("Undo allocation to \(goal.name)")
        }
        guard case .money(let amount) = goal.target else { return Text("") }
        return Text("Allocate \(format.amount(amount)) to \(goal.name)")
    }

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
                    Text("Allocated")
                } else {
                    Text("Allocate")
                }
            }
            .foregroundStyle(isClaimed ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background { surface }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isClaimed ? Text("Undo allocation") : Text("Allocate"))
        .accessibilityHint(hint)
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
            item: GoalRowModel(goal: Goal(name: "Some goal", target: .money(100)),
                            availableSavings: 20, startDate: nil, now: Date()),
            onEdit: {}
        )
        .environment(try! AiteSession(store: AiteStore()))
    }
}
