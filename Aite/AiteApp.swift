//
//  AiteApp.swift
//  Aite
//
//  Created by Jose Tlacuilo on 22/03/25.
//

import SwiftUI

@main
struct AiteApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-testLiveSavings") {
                AiteView(goalsService: FakeGoalsServiceForUI(), savingsService: FakeSavingsServiceForUI(
                    savingsStartDate: Date(),
                    savingItems: [SavingItem(description: "Work", monthlyAmount: Utils.secondsInMonth)]))
                    .defaultAppStorage(UserDefaults(suiteName: "Aite.LiveSavingsTests")!)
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
