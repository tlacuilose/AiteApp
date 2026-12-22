//
//  GoalDrag.swift
//  Aite
//
//  Created by Jose Tlacuilo on 21/12/26.
//

import SwiftUI

struct GoalDrag: Gesture {
    let changed: (DragGesture.Value) -> Void
    let ended: () -> Void

    var body: some Gesture {
        LongPressGesture(minimumDuration: 0.38)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                if case .second(true, let drag?) = value { changed(drag) }
            }
            .onEnded { value in
                if case .second(true, let drag?) = value { changed(drag) }
                ended()
            }
    }
}

@Observable final class GoalLift {
    let item: GoalPlant
    let bounds: CGRect
    let frames: [UUID: CGRect]
    var translation: CGSize = .zero
    var placement: GoalPlacement?

    init(item: GoalPlant, bounds: CGRect, frames: [UUID: CGRect]) {
        self.item = item
        self.bounds = bounds
        self.frames = frames
    }

    // Preserve the original grab point even when the list opens a gap.
    var center: CGPoint {
        CGPoint(x: bounds.midX + translation.width, y: bounds.midY + translation.height)
    }

    private var candidate: GoalPlacement?

    func update(_ value: DragGesture.Value, goals: [Goal], animation: Animation?) {
        translation = value.translation
        let proposed = proposal(at: value.location, goals: goals)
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
