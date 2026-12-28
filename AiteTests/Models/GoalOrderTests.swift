import Foundation
import Testing
@testable import Aite

struct GoalOrderTests {
    let now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(3600)

    @Test func sequenceUsesFinalFundingDayWithoutChangingAllocation() throws {
        let service = FakeSavingsService()
        try service.setSavingsStartDate(Date().addingTimeInterval(-86_400))
        try service.setSavingItems([SavingItem(description: "Work", monthlyAmount: 100)])
        let savings = SavingsViewModel(savingsService: service, goalsService: GoalsService(defaults: FakeUserDefaults()))
        let first = Goal(name: "First", target: .money(100))
        let last = Goal(name: "Last", target: .money(200), follows: first.id)
        let middle = Goal(name: "Middle", target: .timeframe(months: 2))
        let rows = GoalRowModel.rows([first, last, middle], savings: savings, now: savings.balanceDate)
        let sorted = GoalOrder.earliest.ordered(rows, now: savings.balanceDate)
        #expect(sorted.map(\.goal) == [middle, first, last])
        #expect(sorted.last?.waitingFor == first.name)
        #expect(sorted.last?.progress == rows[1].progress)
        #expect(sorted.last?.estimatedCompletionDate == nil)
        #expect(sorted.last?.pendingCompletion == rows[1].pendingCompletion)
        #expect(GoalOrder.latest.ordered(rows, now: savings.balanceDate).map(\.goal) == [first, last, middle])
        #expect(GoalOrder.custom.next.next.next == .custom)
        #expect(GoalOrder.custom.ordered(rows, now: savings.balanceDate).map(\.goal) == [first, last, middle])
    }

    @Test func datesUseCalendarDaysAndUnknownsStayLast() {
        func row(_ name: String, _ target: GoalTarget = .money(100), claimed: Bool = false,
                 seconds: Double? = nil, start: Date? = nil) -> GoalRowModel {
            GoalRowModel(goal: Goal(name: name, target: target, isClaimed: claimed),
                         availableSavings: 10, startDate: start, now: now,
                         fundingDate: seconds.map { now.addingTimeInterval($0) })
        }
        let rows = [
            row("Unknown"), row("A", seconds: 90_000), row("Claimed", claimed: true),
            row("Ready", .money(5)), row("No start", .timeframe(days: 1)),
            row("B", seconds: 86_400), row("Past", .timeframe(days: 1), start: now.addingTimeInterval(-259_200))
        ]
        let unknown = ["Unknown", "Claimed", "No start"]
        #expect(GoalOrder.earliest.ordered(rows, now: now).map(\.goal.name) == ["Past", "Ready", "A", "B"] + unknown)
        #expect(GoalOrder.latest.ordered(rows, now: now).map(\.goal.name) == ["A", "B", "Ready", "Past"] + unknown)
    }
}
