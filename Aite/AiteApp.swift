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
                let bike = Goal(name: "Bike", target: .money(200), showsEstimatedCompletionDate: true)
                AiteView(goalsService: FakeGoalsServiceForUI(goals: [
                    bike,
                    Goal(name: "Helmet", target: .money(400), showsEstimatedCompletionDate: true, follows: bike.id),
                    Goal(name: "Trip", target: .timeframe(months: 4)),
                    Goal(name: "Camp", target: .timeframe(months: 9))
                ]), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date().addingTimeInterval(-86_400),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: 100)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.GoalOrderTests")!)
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
