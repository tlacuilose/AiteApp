//
//  GoalSequenceTests.swift
//  Aite
//
//  Created by Jose Tlacuilo on 21/12/26.
//

import Foundation
import Testing
@testable import Aite

struct GoalSequenceTests {
    let bike = Goal(name: "Bicycle", target: .money(500))
    let camera = Goal(name: "Camera", target: .money(300), showsEstimatedCompletionDate: true)
    let trip = Goal(name: "Trip", target: .money(600))
    let time = Goal(name: "Time", target: .timeframe(days: 3))
    let service = GoalsService(defaults: FakeUserDefaults())

    @Test func insertMoveAndDeleteReconnectNeighbors() throws {
        let first = try [bike, camera, trip].placing(camera, at: .follows(bike.id))
        let inserted = try first.placing(trip, at: .follows(bike.id))
        #expect(inserted.map(\.id) == [bike.id, trip.id, camera.id])
        #expect(inserted.map(\.follows) == [nil, bike.id, trip.id])
        let moved = try inserted.placing(bike, at: .follows(camera.id))
        #expect(moved.map(\.follows) == [nil, trip.id, camera.id])
        let outside = try inserted.placing(trip, at: .afterGroup(camera.id))
        #expect(outside.map(\.follows) == [nil, bike.id, nil])
        try service.saveGoals(inserted)
        try service.removeGoal(trip)
        #expect(service.getAllGoals() == Array(first.prefix(2)))
    }

    @Test func editorCanCreateUnlinkAndConvert() throws {
        try service.addGoal(bike)
        var next = camera
        next.follows = bike.id
        try service.addGoal(next)
        var last = trip
        last.follows = camera.id
        try service.addGoal(last)
        let linked = service.getAllGoals()
        #expect(linked.map(\.follows) == [nil, bike.id, camera.id])
        let separate = try linked.editing(bike, detachHead: true)
        #expect(separate.map(\.follows) == [nil, camera.id, nil])
        try service.updateGoal(goalId: camera.id, newGoal: camera)
        #expect(service.getAllGoals().map(\.follows) == [nil, bike.id, nil])
        try service.saveGoals(linked)
        try service.updateGoal(goalId: camera.id, newGoal: Goal(id: camera.id, name: "Time", target: time.target))
        #expect(service.getAllGoals().map(\.follows) == [nil, bike.id, nil])
    }

    @Test func invalidSequencesNeverReplaceStoredGoals() throws {
        try service.addGoal(bike)
        var second = camera
        second.follows = bike.id
        var branch = trip
        branch.follows = bike.id
        var cycle = bike
        cycle.follows = camera.id
        let credit = Goal(name: "Credit", target: .money(50), isCredit: true, follows: bike.id)
        for bad in [[cycle, second], [bike, second, branch], [second], [bike, credit]] {
            #expect(throws: SequenceError.self) { try service.saveGoals(bad) }
        }
        #expect(throws: SequenceError.self) { try [bike, time].placing(time, at: .follows(bike.id)) }
        #expect(throws: SequenceError.self) { try [bike, time].placing(bike, at: .follows(time.id)) }
        #expect(throws: SequenceError.self) { try [bike].placing(bike, at: .follows(bike.id)) }
        #expect(service.getAllGoals() == [bike])
    }

    @Test func claimPreservesFundingAndEstimate() throws {
        let savings = FakeSavingsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-5.5 * Utils.secondsInMonth))
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        let chain = try [bike, camera, trip].placing(camera, at: .follows(bike.id))
        try service.saveGoals(chain)
        let summary = SavingsViewModel(savingsService: savings, goalsService: service)
        let vm = GoalsViewModel(goalsService: service, onGoalsChanged: summary.loadData)
        let before = GoalRowModel.rows(vm.goals, savings: summary, now: Date())
        #expect(abs(summary.availableSavings - 550) < 0.01)
        #expect(abs(before[1].progress - 50.0 / 300) < 0.001)
        #expect(abs(before[2].progress - 550.0 / 600) < 0.001)
        let date = try #require(before[1].estimatedCompletionDate)
        #expect(abs(date.timeIntervalSinceNow - 2.5 * Utils.secondsInMonth) < 1)
        try vm.claimGoal(bike, context: .money(availableSavings: summary.availableSavings))
        let after = GoalRowModel.rows(vm.goals, savings: summary, now: Date())
        #expect(abs(summary.availableSavings - 50) < 0.01)
        #expect(abs(after[1].progress - before[1].progress) < 0.001)
        let newDate = try #require(after[1].estimatedCompletionDate)
        #expect(abs(newDate.timeIntervalSince(date)) < 0.01)
        #expect(after[1].waitingFor == nil)
        try vm.undoClaimGoal(vm.goals[0])
        #expect(vm.goals == chain)
    }

    @Test func waitingGoalsCannotClaimAndUndoRunsInReverse() throws {
        let savings = FakeSavingsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-Utils.secondsInMonth))
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 1000)])
        let chain = try [bike, camera].placing(camera, at: .follows(bike.id))
        try service.saveGoals(chain)
        let vm = GoalsViewModel(goalsService: service)
        let summary = SavingsViewModel(savingsService: savings, goalsService: service)
        let row = GoalRowModel.rows(vm.goals, savings: summary, now: Date())[1]
        let context = try #require(row.context)
        #expect(row.goal.status(context: context) == .waiting)
        #expect(!row.isAchieved)
        #expect(throws: GoalClaimError.self) { try vm.claimGoal(row.goal, context: context) }
        try vm.claimGoal(bike, context: .money(availableSavings: 1000))
        try vm.claimGoal(vm.goals[1], context: .money(availableSavings: 500))
        #expect(throws: SequenceError.self) { try vm.undoClaimGoal(vm.goals[0]) }
        #expect(vm.goals.map(\.isClaimed) == [true, true])
    }

    @Test func creditIsReservedOnlyOnce() throws {
        let savings = FakeSavingsService()
        try savings.setSavingsStartDate(Date().addingTimeInterval(-Utils.secondsInMonth))
        try savings.setSavingItems([SavingItem(description: "Work", monthlyAmount: 300)])
        let credit = Goal(name: "Credit", target: .money(500), isCredit: true)
        let chain = try [credit, camera].placing(camera, at: .follows(credit.id))
        try service.saveGoals(chain)
        let summary = SavingsViewModel(savingsService: savings, goalsService: service)
        let rows = GoalRowModel.rows(chain, savings: summary, now: Date())
        #expect(abs(summary.availableSavings + 200) < 0.01)
        let estimate = try #require(rows[1].estimatedCompletionDate)
        #expect(abs(estimate.timeIntervalSinceNow - 500.0 / 300 * Utils.secondsInMonth) < 1)
        #expect(rows[1].waitingFor == credit.name)
    }

    @Test func dragPreservesGrabPointAcrossDropZones() {
        let bounds = CGRect(x: 20, y: 200, width: 320, height: 80)
        let item = GoalRowModel(goal: camera, availableSavings: 550, startDate: nil, now: Date())
        let lift = GoalLift(item: item, bounds: bounds, frames: [camera.id: bounds])
        lift.translation = CGSize(width: -145, height: 93)
        #expect(lift.center == CGPoint(x: 35, y: 333))
        lift.placement = .follows(bike.id)
        lift.translation = CGSize(width: 170, height: -110)
        #expect(lift.center == CGPoint(x: 350, y: 130))
        lift.placement = .beforeGroup(bike.id)
        #expect(lift.center == CGPoint(x: 350, y: 130))
        lift.translation = .zero
        #expect(lift.center == CGPoint(x: 180, y: 240))
    }

    @Test func dragDistinguishesParentGapAndLastFollower() throws {
        let rows = [bike, camera]
        let top = CGRect(x: 0, y: 0, width: 320, height: 80)
        let bottom = top.offsetBy(dx: 0, dy: 80)
        let frames = [bike.id: top, camera.id: bottom]
        let item = GoalRowModel(goal: camera, availableSavings: 550, startDate: nil, now: Date())
        let lift = GoalLift(item: item, bounds: bottom, frames: frames)
        lift.translation.height = -80
        #expect(lift.proposal(at: CGPoint(x: 160, y: 40), goals: rows) == .follows(bike.id))
        // The side inset is still part of the target while dragging near the screen edge.
        #expect(lift.proposal(at: CGPoint(x: -15, y: 40), goals: rows) == .follows(bike.id))
        #expect(lift.proposal(at: CGPoint(x: 335, y: 40), goals: rows) == .follows(bike.id))
        #expect(lift.proposal(at: CGPoint(x: 160, y: 5), goals: rows) == .beforeGroup(bike.id))
        #expect(lift.proposal(at: CGPoint(x: 160, y: -10), goals: rows) == nil)
        let linked = try rows.placing(camera, at: .follows(bike.id))
        let follower = GoalRowModel(goal: linked[1], availableSavings: 50, startDate: nil, now: Date())
        let last = GoalLift(item: follower, bounds: bottom, frames: frames)
        #expect(last.proposal(at: CGPoint(x: 160, y: 155), goals: linked) == nil)
        last.translation.height = 35
        let drop = try #require(last.proposal(at: CGPoint(x: 160, y: 155), goals: linked))
        let restored = try linked.placing(linked[1], at: drop)
        #expect(restored == rows)
    }

    @Test func pinnedDragUsesVisibleSectionsAndKeepsMixedLinks() throws {
        let claimed = Goal(name: "Boots", target: .money(10), isClaimed: true)
        let head = Goal(name: "Pack", target: .money(20), isClaimed: true)
        let tail = Goal(name: "Gloves", target: .money(40), follows: head.id)
        let goals = [bike, claimed, trip, head, tail]
        let display = goals.claimedFirst
        #expect(display == [claimed, head, bike, trip, tail])
        let links = GoalLinks(display: display, goals: goals)
        #expect(links.split == [head.id, tail.id])
        #expect(links.separated[tail.id] == head.name)
        let frames = Dictionary(uniqueKeysWithValues: display.enumerated().map {
            ($1.id, CGRect(x: 0, y: $0 * 80, width: 320, height: 80))
        })
        func lift(_ goal: Goal) -> GoalLift {
            let item = GoalRowModel(goal: goal, availableSavings: 0, startDate: nil, now: Date())
            let lift = GoalLift(item: item, bounds: frames[goal.id]!, frames: frames)
            lift.translation.height = 80
            return lift
        }
        let pin = lift(claimed)
        let free = lift(bike)
        #expect(lift(head).proposal(at: CGPoint(x: 20, y: 5), goals: goals) == nil)
        #expect(lift(tail).proposal(at: CGPoint(x: 20, y: 165), goals: goals) == nil)
        #expect(pin.proposal(at: CGPoint(x: 20, y: 165), goals: goals) == nil)
        #expect(free.proposal(at: CGPoint(x: 20, y: 5), goals: goals) == nil)
        #expect(pin.proposal(at: CGPoint(x: 20, y: 120), goals: goals) == nil)
        #expect(free.proposal(at: CGPoint(x: 20, y: 360), goals: goals) == nil)
        let pinMove = try #require(pin.proposal(at: CGPoint(x: 20, y: 155), goals: goals))
        let freeMove = try #require(free.proposal(at: CGPoint(x: 20, y: 395), goals: goals))
        let moved = try goals.placing(claimed, at: pinMove)
        #expect(moved.claimedFirst == [head, claimed, bike, trip, tail])
        let both = try moved.placing(bike, at: freeMove)
        #expect(both.claimedFirst == [head, claimed, trip, tail, bike])
        try both.validateSequences()
        #expect(both.first { $0.id == tail.id }?.follows == head.id)
        // Crossing the boundary cancels a valid proposal. A projection-only
        // no-op must not save a new underlying order.
        pin.update(at: CGPoint(x: 20, y: 155), translation: pin.translation, goals: goals, animation: nil)
        #expect(pin.placement == pinMove)
        pin.update(at: CGPoint(x: 20, y: 165), translation: pin.translation, goals: goals, animation: nil)
        #expect(pin.placement == nil)
        free.update(at: CGPoint(x: 20, y: 245), translation: free.translation, goals: goals, animation: nil)
        #expect(free.placement == nil)
    }
}
