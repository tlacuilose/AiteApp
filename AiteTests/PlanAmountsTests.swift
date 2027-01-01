import Foundation
import Testing
@testable import Aite

@MainActor struct PlanAmountsTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let item = SavingItem(description: "Work", monthlyAmount: 500)

    @Test func previewPreservesAllocationsAndDoesNotMutate() throws {
        let goal = Goal(name: "Bike", target: .money(800), isClaimed: true, isCredit: true)
        let data = AiteData(goals: [goal], items: [item], start: now.addingTimeInterval(-2 * Utils.secondsInMonth))
        let preview = try #require(MonthlyChange(data, draftStart: nil, original: item, amount: 300, at: now))
        #expect(abs(preview.before.availableSavings - 200) < 1e-8)
        #expect(abs(preview.after.availableSavings + 200) < 1e-8)
        #expect(!preview.willAllocate)
        #expect(data.items == [item] && data.goals == [goal])
        #expect(MonthlyChange(data, draftStart: nil, original: item, amount: 500, at: now) == nil)
        #expect(MonthlyChange(data, draftStart: nil, original: SavingItem(description: "Gone", monthlyAmount: 5),
                              amount: 300, at: now) == nil)
    }

    @Test func previewIncludesOtherItemsDraftDateAndReservations() throws {
        let goal = Goal(name: "Bike", target: .money(800), isCredit: true)
        let data = AiteData(goals: [goal], items: [item])
        let preview = try #require(MonthlyChange(data, draftStart: now.addingTimeInterval(-Utils.secondsInMonth),
                                                original: nil, amount: 301, at: now))
        #expect(preview.after.monthlySavings == 801 && abs(preview.after.availableSavings - 1) < 1e-8)
        #expect(preview.willAllocate)
        #expect(!data.goals[0].isClaimed)
    }

    @Test func currencyAndSubunitShortfall() {
        let locale = Locale(identifier: "en_US")
        let legacy = PlanAmounts(AiteData(items: [item]), locale: locale)
        #expect(legacy.code == nil && legacy.amount(1250.5) == "1,250.5")
        let tagged = PlanAmounts(AiteData(currencyCode: "EUR"), locale: locale)
        #expect(tagged.amount(1250.5) == "€1,250.50")
        #expect(tagged.magnitude(-0.001).contains("0.01"))
        #expect(tagged.magnitude(-0.02) == "€0.02")
    }

    @Test func receiptUsesCommittedGoalAndInvalidatesOnEdit() throws {
        let store = try AiteStore()
        let goal = Goal(name: "Trip", target: .money(20))
        try store.commit(AiteData(goals: [goal], items: [item], start: Date().addingTimeInterval(-864000)),
                         journal: Journal())
        let session = try AiteSession(store: store)
        try session.claimGoal(goal)
        let receipt = try #require(session.allocationFeedback?.goal)
        #expect(receipt.isClaimed)
        try session.refresh()
        #expect(session.allocationFeedback?.goal == receipt)
        try session.undoClaimGoal(receipt)
        #expect(session.allocationFeedback == nil && !session.goals[0].isClaimed)
        #expect(throws: GoalsServiceError.self) { try session.undoClaimGoal(receipt) }
    }

    @Test func automaticGroupCountsOnce() throws {
        let store = try AiteStore()
        let goals = [60.0, 40.0].map { Goal(name: "Goal", target: .money($0), isCredit: true) }
        try store.commit(AiteData(goals: goals, items: [item], start: now), journal: Journal())
        let session = try AiteSession(store: store, now: now)
        #expect(session.allocationFeedback == nil)
        try session.refresh(at: now.addingTimeInterval(Utils.secondsInMonth))
        #expect(session.allocationFeedback?.automatic == true && session.allocationFeedback?.goal == nil)
        #expect(abs(session.savings.availableSavings - 400) < 1e-8)
        #expect(session.goals.filter { $0.isClaimed }.count == 2)
    }
}

extension PlanAmountsTests {
    @Test func previewAndCommitAgreeAtRoundingBoundary() throws {
        let start = now.addingTimeInterval(-Utils.secondsInMonth)
        let accrued = Utils.calculateAccruedSavings(from: start, to: now, monthlySavings: 800)
        let added = SavingItem(description: "Extra", monthlyAmount: 300)
        for target in [800.0, accrued, accrued + 0.001] {
            let goal = Goal(name: "Bike", target: .money(target), isCredit: true)
            var data = AiteData(goals: [goal], items: [item], start: start, currencyCode: "USD")
            let preview = try #require(MonthlyChange(data, draftStart: nil, original: nil,
                                                    amount: added.monthlyAmount, at: now))
            data.items.append(added)
            let store = try AiteStore()
            try store.commit(data, journal: Journal())
            let session = try AiteSession(store: store, now: now)
            #expect(preview.after.availableSavings == session.savings.availableSavings)
            #expect(preview.willAllocate == session.goals[0].isClaimed)
            #expect(preview.willAllocate == (accrued >= target))
            if target > accrued {
                let format = PlanAmounts(data, locale: Locale(identifier: "en_US"))
                #expect(format.balance(preview.after.availableSavings).contains("0.01"))
                #expect(format.amount(abs(preview.after.availableSavings)) == "$0.00")
            }
        }
    }
}
