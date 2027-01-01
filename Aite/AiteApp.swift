//
//  AiteApp.swift
//  Aite
//
//  Created by Jose Tlacuilo on 22/03/25.
//

import SwiftUI

@main
struct AiteApp: App {
    @State private var workspace = Workspace()
    #if DEBUG
    private static let estimateDefaults: UserDefaults = {
        let suite = "Aite.EstimateTests"
        let defaults = UserDefaults(suiteName: suite)!
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-resetEstimates") {
            defaults.removePersistentDomain(forName: suite)
            if !arguments.contains("-emptyGoals") {
                try! GoalsService(defaults: defaults).saveGoals([
                    Goal(name: "Piano", target: .timeframe(months: 3)),
                    Goal(name: "Ruta", target: .timeframe(days: 1, weeks: 2, months: 3, years: 1),
                         showsEstimatedCompletionDate: false),
                    Goal(name: "Kayak", target: .money(2500))
                ])
            }
        }
        return defaults
    }()

    private static let pondDefaults: UserDefaults = {
        let suite = "Aite.PondTests"
        let defaults = UserDefaults(suiteName: suite)!
        if ProcessInfo.processInfo.arguments.contains("-resetTestPond") {
            defaults.removePersistentDomain(forName: suite)
            // Legacy assignments for these IDs are marsh marigold and iris.
            try! GoalsService(defaults: defaults).saveGoals([
                Goal(id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
                     name: "Map", target: .money(20)),
                Goal(id: UUID(uuidString: "00000000-0000-0000-0000-000000000007")!,
                     name: "Tent", target: .money(70))
            ])
        }
        return defaults
    }()

    private static var sequenceGoals: [Goal] {
        var goals = [Goal(name: "Bike", target: .money(200))]
        for index in 1...12 {
            goals.append(Goal(name: "Stage \(index)", target: .money(25), follows: goals.last?.id))
        }
        return goals
    }

    private static let liveSavingsDefaults: UserDefaults = {
        let defaults = UserDefaults(suiteName: "Aite.LiveSavingsTests")!
        if ProcessInfo.processInfo.arguments.contains("-resetTestWaterEffect") {
            defaults.removeObject(forKey: GoalWater.preferenceKey)
        }
        return defaults
    }()
    #endif

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-testEstimates") {
                FixtureView(goalsService: GoalsService(defaults: Self.estimateDefaults),
                         savingsService: FakeSavingsServiceForUI(
                            savingsStartDate: ProcessInfo.processInfo.arguments.contains("-noStart")
                                ? nil : Date().addingTimeInterval(-30 * 86_400),
                            savingItems: [SavingItem(description: "Work", monthlyAmount: 100)]))
                    .defaultAppStorage(Self.estimateDefaults)
            } else if ProcessInfo.processInfo.arguments.contains("-testLiveSavings") {
                FixtureView(goalsService: FakeGoalsServiceForUI(), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date(),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)]))
                    .defaultAppStorage(Self.liveSavingsDefaults)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalSequence") {
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: Self.sequenceGoals), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 100)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalSequenceTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testSequenceRanking") {
                let head = Goal(name: "Boots", target: .money(10))
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Trip", target: .timeframe(days: 10)),
                    head, Goal(name: "Pack", target: .money(180), follows: head.id)
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth * 10 / 86_400)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.SequenceRankingTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalOrder") {
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Tent", target: .money(100)),
                    Goal(name: "Kayak", target: .money(200), showsEstimatedCompletionDate: true),
                    Goal(name: "Map", target: .money(20))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-900),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth / 6)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalOrderTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testLiveGoalFilter") {
                // The money and timeframe targets finish together 15 seconds after launch.
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Tent", target: .money(100)),
                    Goal(name: "Trip", target: .timeframe(days: 1))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(15 - 86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth / 864)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.LiveGoalFilterTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testClaimOrder") {
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Tent", target: .money(100)),
                    Goal(name: "Pack", target: .money(50)),
                    Goal(name: "Map", target: .money(20))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 1000 * Utils.secondsInMonth / 86_400)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.ClaimOrderTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testMixedDrag") {
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Map", target: .money(40)),
                    Goal(name: "Tent", target: .money(20), isClaimed: true),
                    Goal(name: "Pack", target: .money(80)),
                    Goal(name: "Trail", target: .money(30))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 12_000)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.MixedDragTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalVisibility") {
                let first = Goal(name: "Boots", target: .money(10), isClaimed: true)
                let second = Goal(name: "Pack", target: .money(20), isClaimed: true, follows: first.id)
                let third = Goal(name: "Rope", target: .money(30), follows: second.id)
                let fourth = Goal(name: "Gloves", target: .money(40), follows: third.id)
                let hike = Goal(name: "Hike", target: .timeframe(days: 1))
                let history = [first, second, third, fourth, hike]
                let mixed = [
                    Goal(name: "Trail", target: .money(75)), first, second, third,
                    fourth, Goal(name: "Tent", target: .money(200), follows: fourth.id),
                    hike, Goal(name: "Trip", target: .timeframe(days: 4))
                ]
                let onlyHistory = ProcessInfo.processInfo.arguments.contains("-historyOnly")
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: onlyHistory ? history : mixed),
                         savingsService: FakeSavingsServiceForUI(
                            savingsStartDate: Date().addingTimeInterval(-2 * 86_400),
                            savingItems: [SavingItem(description: "Work", monthlyAmount: 2500)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalVisibilityTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testPond") {
                FixtureView(goalsService: GoalsService(defaults: Self.pondDefaults),
                         savingsService: FakeSavingsServiceForUI(
                            savingsStartDate: Date().addingTimeInterval(-12 * 86_400),
                            savingItems: [SavingItem(description: "Work", monthlyAmount: 300)]))
                    .defaultAppStorage(Self.pondDefaults)
            } else if ProcessInfo.processInfo.arguments.contains("-testGardenPlacement") {
                FixtureView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Trip", target: .money(100)),
                    Goal(name: "Week", target: .timeframe(days: 7)),
                    Goal(name: "Bike", target: .money(50), isCredit: true),
                    Goal(name: "Month", target: .timeframe(months: 1))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-10 * 86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 900)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GardenPlacementTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalScrolling") {
                let claimed = ProcessInfo.processInfo.arguments.contains("-testGardenPaging")
                FixtureView(goalsService: FakeGoalsServiceForUI(scrollableGoalCount: 14, claimed: claimed),
                         savingsService: FakeSavingsServiceForUI())
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalScrollingTests")!)
            } else {
                WorkspaceView(workspace: workspace)
                    .defaultAppStorage(workspace.defaults)
            }
            #else
            WorkspaceView(workspace: workspace)
            #endif
        }
    }
}
