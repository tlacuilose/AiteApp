import CanopyKit
import SwiftUI

extension GoalPlant {
    private var progressFill: Color {
        switch goal.target {
        case .money: .green.opacity(0.17)
        case .timeframe: Color(red: 0.94, green: 0.64, blue: 0.22).opacity(0.24)
        }
    }

    var rowBackground: some View {
        GeometryReader { proxy in
            Color(uiColor: .secondarySystemGroupedBackground)
                .overlay(alignment: .leading) {
                    progressFill.frame(width: proxy.size.width * plant.growth)
                }
        }
    }
}

struct GoalRow: View {
    @EnvironmentObject private var vm: GoalsViewModel

    let item: GoalPlant
    private var goal: Goal { item.goal }
    private var progressContext: GoalProgressContext? { item.context }
    let onEdit: () -> Void

    @State private var errorMessage: String?
    @State private var showingError = false

    private var resolvedTarget: ResolvedGoalTarget? {
        progressContext.flatMap { goal.resolvedTarget(context: $0) }
    }

    @ViewBuilder
    private var completionEstimate: some View {
        if let date = item.estimatedCompletionDate {
            Text("Estimated \(date.formatted(date: .abbreviated, time: .omitted))")
        } else {
            Text("Estimate unavailable")
        }
    }

    private func statusLabel(_ status: GoalStatus) -> Text {
        switch status {
        case .inProgress: Text("In Progress")
        case .waiting: Text("Waiting")
        case .ready: Text("Ready")
        case .claimed: Text("Claimed")
        case .completed: Text("Completed")
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onEdit) {
                HStack(spacing: 8) {
                    GoalPlantIcon(plant: item.plant)
                        .frame(width: 48, height: 48)
                        .accessibilityHidden(true)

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
                            if let name = item.waitingFor, let progressContext,
                               goal.status(context: progressContext) == .waiting {
                                Label("Waiting for \(name)", systemImage: "lock.fill")
                                    .font(.caption)
                            }
                            if goal.showsEstimatedCompletionDate, let progressContext,
                               goal.status(context: progressContext) == .inProgress {
                                completionEstimate
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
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
            .accessibilityValue(progressContext.map {
                statusLabel(goal.status(context: $0)) + Text(verbatim: " ") + Text("\(Int(item.plant.growth * 100))%")
            } ?? Text(""))
            .accessibilityHint(item.waitingFor.map { Text("Follows \($0)") } ?? Text("Edit Goal"))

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

private struct GoalPlantIcon: View {
    let plant: Plant

    var body: some View {
        Canvas { graphics, size in
            graphics.withCGContext { context in
                let bounds = Self.visibleBounds(of: plant)
                let scale = 0.9 * min(size.width / bounds.width, size.height / bounds.height)
                context.clip(to: CGRect(origin: .zero, size: size))
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                context.translateBy(x: -bounds.midX, y: -bounds.midY)
                plant.draw(in: context, size: Self.sampleSize)
            }
        }
    }

    // Measure a small opacity mask, then redraw the original artwork at display resolution.
    private static let sampleSize = CGSize(width: 128, height: 128)

    private static func visibleBounds(of plant: Plant) -> CGRect {
        let side = Int(sampleSize.width)
        let full = CGRect(origin: .zero, size: sampleSize)
        guard let mask = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                   bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let pixels = mask.data?.assumingMemoryBound(to: UInt8.self) else { return full }
        defer { withExtendedLifetime(mask) {} }
        mask.clear(full)
        mask.translateBy(x: 0, y: sampleSize.height)
        mask.scaleBy(x: 1, y: -1)
        plant.draw(in: mask, size: sampleSize)

        // Ignore the faint ground shadow so it doesn't shrink a narrow seedling.
        var left = side, top = side, right = -1, bottom = -1
        for y in 0..<side {
            for x in 0..<side where pixels[(y * side + x) * 4 + 3] > 96 {
                left = min(left, x)
                right = max(right, x)
                top = min(top, y)
                bottom = max(bottom, y)
            }
        }
        guard right >= left else { return full }
        return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
            .insetBy(dx: -1, dy: -1)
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
            item: GoalPlant(goal: Goal(name: "Some goal", target: .money(100)),
                            availableSavings: 20, startDate: nil, now: Date()),
            onEdit: {}
        )
        .environmentObject(GoalsViewModel(goalsService: FakeGoalsServiceForUI()))
    }
}
