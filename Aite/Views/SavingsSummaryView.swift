import SwiftUI

struct SavingsSummaryView: View {
    let elapsedTimeText: String
    let availableSavings: Double
    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize = 72

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var amountStyle: some ShapeStyle {
        let solid = reduceTransparency || contrast == .increased
        let mint = Color(red: 0.81, green: 1, blue: 0.94)
        return LinearGradient(
            colors: solid ? [.white, .white] : [.white, mint.opacity(0.85), .white.opacity(0.9)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    var body: some View {
        let format = MoneyInputFormat(locale: locale)
        VStack(spacing: 4) {
            Text("Planning coins")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 8) {
                PlanningCoin(size: 48)
                Text(verbatim: format.digits(availableSavings))
            }
            .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(amountStyle)
            .lineLimit(1)
            .minimumScaleFactor(0.35)
            .accessibilityRepresentation {
                Text("Available Savings")
                    .accessibilityValue(Text(verbatim: format.display(availableSavings)))
            }

            Text(elapsedTimeText)
                .font(.headline)
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.55), radius: 1, y: 0.5)
        .shadow(color: .black.opacity(0.24), radius: 3, y: 1)
    }
}

#Preview {
    SavingsSummaryView(elapsedTimeText: "1 Day 2 Hours", availableSavings: 500.0)
        .background(Color.green)
}
