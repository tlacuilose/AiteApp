import SwiftUI

struct SavingsSummaryView: View {
    let elapsedTimeText: String
    let availableSavings: Double
    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize = 44

    var body: some View {
        let amount = availableSavings.formatted(
            .currency(code: Locale.current.currency?.identifier ?? "USD"))
        VStack(spacing: 8) {
            Text(amount)
                .accessibilityLabel("Available Savings")
                .accessibilityValue(Text(amount))
                .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text(elapsedTimeText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

#Preview {
    SavingsSummaryView(elapsedTimeText: "1 Day 2 Hours", availableSavings: 500.0)
        .background(Color(uiColor: .systemGroupedBackground))
}
