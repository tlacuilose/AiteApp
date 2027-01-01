import SwiftUI

/// Keep the stored denomination independent of the device’s number separators.
/// Existing untagged amounts cannot establish their original currency from this device.
struct PlanAmounts {
    let code: String?
    let locale: Locale

    init(_ data: AiteData, locale: Locale) {
        self.locale = locale
        code = data.currencyCode ?? (data.hasMoney ? nil : (locale.currency?.identifier ?? "USD"))
    }

    func amount(_ value: Double) -> String {
        guard let code else {
            return value.formatted(.number.locale(locale).precision(.fractionLength(0...6)))
        }
        return value.formatted(.currency(code: code).locale(locale))
    }

    func magnitude(_ value: Double) -> String {
        let number = abs(value)
        if number > 0, amount(number) == amount(0) {
            var digits: Int32 = 6
            if let code { CFNumberFormatterGetDecimalInfoForCurrencyCode(code as CFString, &digits, nil) }
            let unit = amount(pow(10.0, -Double(digits)))
            return String(localized: "Less than \(unit)")
        }
        return amount(number)
    }

    func balance(_ value: Double) -> String {
        let number = magnitude(value)
        return value < 0 ? String(localized: "\(number) short") : String(localized: "\(number) left")
    }
}

struct PlanExplanation: View {
    let data: AiteData
    var body: some View {
        if data.hasMoney && data.currencyCode == nil {
            Text("This plan has no saved currency. Check the original unit before editing or syncing. Aite doesn’t convert amounts.")
        }
        Text("Based on your entries. Aite doesn’t connect to your bank, move money or make loans.")
        Text("We apply the current monthly amount from the start date using 30.44 days per month. Each reserved or allocated goal counts once.")
            .accessibilityIdentifier("savingsExplanation")
    }
}

/// Compute both sides at the same instant, with the same deductions as the live plan.
struct MonthlyChange {
    let before: SavingsViewModel
    let after: SavingsViewModel
    let willAllocate: Bool

    init?(_ current: AiteData, draftStart: Date?, original: SavingItem?, amount: Double, at now: Date) {
        guard amount.isFinite, amount > 0, amount != original?.monthlyAmount else { return nil }
        var proposed = current
        if let original {
            guard let index = proposed.items.firstIndex(where: { $0.id == original.id }),
                  proposed.items[index].monthlyAmount == original.monthlyAmount else { return nil }
            proposed.items[index].monthlyAmount = amount
        } else {
            proposed.items.append(SavingItem(description: "", monthlyAmount: amount))
        }
        proposed.start = draftStart ?? current.start
        before = SavingsViewModel(current, at: now)
        after = SavingsViewModel(proposed, at: now)
        willAllocate = proposed.start != nil && after.availableSavings >= 0 &&
            proposed.goals.contains { goal in
                guard case .money(let target) = goal.target else { return false }
                return goal.isCredit && !goal.isClaimed && target > 0
            }
    }
}

struct MonthlyChangeView: View {
    let change: MonthlyChange
    let format: PlanAmounts

    var body: some View {
        Section {
            LabeledContent("Monthly total") {
                Text(verbatim: format.amount(change.after.monthlySavings))
            }
            if change.after.savingsStartDate != nil {
                if change.before.savingsStartDate != nil {
                    LabeledContent("Before") {
                        Text(verbatim: format.balance(change.before.availableSavings))
                    }
                }
                LabeledContent("After") {
                    Text(verbatim: format.balance(change.after.availableSavings))
                        .bold()
                        .foregroundStyle(.primary)
                }
            }
        } header: {
            Text("Change to your plan")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let start = change.after.savingsStartDate {
                    Text("Recalculated from \(start.formatted(date: .abbreviated, time: .omitted)). Existing allocations stay in place.")
                    if change.willAllocate {
                        Text("Pending reservations will be allocated automatically.")
                    }
                } else {
                    Text("Set a savings start date")
                }
            }
            .accessibilityIdentifier("rateImpact")
        }
    }
}
