//
//  GoalDrag.swift
//  Aite
//
//  Created by Jose Tlacuilo on 21/12/26.
//

import SwiftUI

// A swipe belongs to the list. Only a stationary hold starts reordering.
struct GoalDrag: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let changed: (CGPoint, CGSize) -> Void
    let ended: (_ commit: Bool) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var origin: CGPoint?

        // Let the hold begin over a row button. An ordinary pan cancels the hold.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0.45
        press.allowableMovement = 8
        press.isEnabled = isEnabled
        press.delegate = context.coordinator
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        press.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.location(in: .global)
        switch press.state {
        case .began:
            context.coordinator.origin = point
            changed(point, .zero)
        case .changed, .ended:
            guard let origin = context.coordinator.origin else { return }
            changed(point, CGSize(width: point.x - origin.x, height: point.y - origin.y))
            if press.state == .ended {
                context.coordinator.origin = nil
                ended(true)
            }
        case .cancelled, .failed:
            context.coordinator.origin = nil
            ended(false)
        default:
            break
        }
    }
}

@Observable final class GoalLift {
    let item: GoalRowModel
    let bounds: CGRect
    let frames: [UUID: CGRect]
    var translation: CGSize = .zero
    var placement: GoalPlacement?

    init(item: GoalRowModel, bounds: CGRect, frames: [UUID: CGRect]) {
        self.item = item
        self.bounds = bounds
        self.frames = frames
    }

    // Preserve the original grab point even when the list opens a gap.
    var center: CGPoint {
        CGPoint(x: bounds.midX + translation.width, y: bounds.midY + translation.height)
    }

    private var candidate: GoalPlacement?

    func update(at point: CGPoint, translation: CGSize, goals: [Goal], animation: Animation?) {
        self.translation = translation
        let proposed = proposal(at: point, goals: goals)
        guard proposed != candidate else { return }
        candidate = proposed

        // Only validate and animate when crossing into a different drop zone.
        var destination: GoalPlacement?
        if let proposed, let next = try? goals.placing(item.goal, at: proposed), next != goals {
            destination = proposed
        }
        withAnimation(animation) { placement = destination }
    }

    // Keep the hit zones stable as the placeholder moves through the list.
    func proposal(at point: CGPoint, goals: [Goal]) -> GoalPlacement? {
        guard abs(translation.height) >= 8,
              let hit = frames.first(where: { $0.value.insetBy(dx: -20, dy: 0).contains(point) }),
              let index = goals.firstIndex(where: { $0.id == hit.key }) else { return nil }
        let target = goals[index]
        let fraction = (point.y - hit.value.minY) / hit.value.height
        let group = goals.groupRange(at: index)
        if target.id == item.id {
            // Let the last follower drop just below its sequence, even at the end of the list.
            guard let previous = target.follows, fraction > 0.76, group.upperBound == index + 1
            else { return nil }
            return .afterGroup(previous)
        }
        let placement: GoalPlacement
        if fraction < 0.24 && group.lowerBound == index {
            placement = .beforeGroup(target.id)
        } else if fraction > 0.76 && group.upperBound == index + 1 {
            placement = .afterGroup(target.id)
        } else if item.goal.isMoney && target.isMoney {
            placement = .follows(target.id)
        } else {
            placement = fraction < 0.5 ? .beforeGroup(target.id) : .afterGroup(target.id)
        }
        return placement
    }
}
