//
//  GoalsCollection.swift
//  Aite
//
//  Created by Jose Tlacuilo on 27/03/25.
//
import SwiftUI

struct GoalsCollection: View {
    @EnvironmentObject var vm: GoalsViewModel
    @EnvironmentObject var savings: SavingsViewModel

    var body: some View {
        Section("Goals") {
            if let savingsStartDate = savings.savingsStartDate {
                if !vm.goals.isEmpty {
                    ForEach(vm.goals) { goal in
                        switch goal.construction {
                        case .money:
                            GoalDetail(goal: goal, goalReference: .money(from: savings.availableSavings))
                        case .timeframe:
                            GoalDetail(
                                goal: goal,
                                goalReference: .timeframe(from: savingsStartDate, to: Date())
                            )
                        }
                    }
                } else {
                    Text("No goals yet")
                        .foregroundStyle(.secondary)
                        .italic()
                }
            } else {
                Text("Please add a start date")
                    .foregroundStyle(.secondary)
                    .italic()
            }
        }
    }
}

#Preview {
    let goalsService = FakeGoalsServiceForUI()
    List {
        GoalsCollection()
            .environmentObject(GoalsViewModel(goalsService: goalsService))
            .environmentObject(SavingsViewModel(
                savingsService: FakeSavingsServiceForUI(savingsStartDate: Date()),
                goalsService: goalsService))
    }
}

#Preview("No goals") {
    let goalsService = FakeGoalsServiceForUI(clearGoals: true)
    List {
        GoalsCollection()
            .environmentObject(GoalsViewModel(goalsService: goalsService))
            .environmentObject(SavingsViewModel(
                savingsService: FakeSavingsServiceForUI(savingsStartDate: Date()),
                goalsService: goalsService))
    }
}

#Preview("Not configured") {
    List {
        GoalsCollection()
            .environmentObject(GoalsViewModel(goalsService: FakeGoalsServiceForUI()))
            .environmentObject(SavingsViewModel(
                savingsService: FakeSavingsServiceForUI(),
                goalsService: FakeGoalsServiceForUI()))
    }
}
