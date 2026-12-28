//
//  AiteApp.swift
//  Aite
//
//  Created by Jose Tlacuilo on 22/03/25.
//

import SwiftUI

@main
struct AiteApp: App {
    #if DEBUG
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
            defaults.removeObject(forKey: "goalWaterEnabled")
        }
        return defaults
    }()
    #endif

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-testLiveSavings") {
                AiteView(goalsService: FakeGoalsServiceForUI(), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date(),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)]))
                    .defaultAppStorage(Self.liveSavingsDefaults)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalSequence") {
                AiteView(goalsService: FakeGoalsServiceForUI(goals: Self.sequenceGoals), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 100)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalSequenceTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalOrder") {
                AiteView(goalsService: FakeGoalsServiceForUI(goals: [
                    Goal(name: "Tent", target: .money(100)),
                    Goal(name: "Kayak", target: .money(200), showsEstimatedCompletionDate: true),
                    Goal(name: "Map", target: .money(20))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-900),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth / 6)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalOrderTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGoalVisibility") {
                let first = Goal(name: "Boots", target: .money(10), isClaimed: true)
                let second = Goal(name: "Pack", target: .money(20), isClaimed: true, follows: first.id)
                let third = Goal(name: "Rope", target: .money(30), follows: second.id)
                let history = [first, second, Goal(name: "Hike", target: .timeframe(days: 1))]
                let mixed = [
                    Goal(name: "Trail", target: .money(75)), first, second, third,
                    Goal(name: "Gloves", target: .money(40), follows: third.id),
                    Goal(name: "Hike", target: .timeframe(days: 1))
                ]
                let onlyHistory = ProcessInfo.processInfo.arguments.contains("-historyOnly")
                AiteView(goalsService: FakeGoalsServiceForUI(goals: onlyHistory ? history : mixed),
                         savingsService: FakeSavingsServiceForUI(
                            savingsStartDate: Date().addingTimeInterval(-2 * 86_400),
                            savingItems: [SavingItem(description: "Work", monthlyAmount: 2500)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalVisibilityTests")!)
            } else if ProcessInfo.processInfo.arguments.contains("-testGardenPlacement") {
                AiteView(goalsService: FakeGoalsServiceForUI(goals: [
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
                AiteView(goalsService: FakeGoalsServiceForUI(scrollableGoalCount: 14, claimed: claimed),
                         savingsService: FakeSavingsServiceForUI())
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalScrollingTests")!)
            } else {
                AiteView()
            }
            #else
            AiteView()
            #endif
        }
    }
}
