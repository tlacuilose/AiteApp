import SwiftUI

struct SavingsSummaryView: View {
    let elapsedTimeText: String
    let availableSavings: Double
    var data = AiteData()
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
        let format = PlanAmounts(data, locale: locale)
        let amount = Text(verbatim: format.magnitude(availableSavings))
        let short = availableSavings < 0
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                if short { Text("Shortfall in your plan") }
                else { Text("Estimated amount left") }
                if let code = format.code {
                    Text(verbatim: code).font(.caption.bold())
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.black.opacity(0.28), in: Capsule())
                }
            }
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)

            amount
                .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(amountStyle)
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .accessibilityLabel(short ? Text("Shortfall in your plan") : Text("Estimated amount left in your plan"))
                .accessibilityValue(amount)

            if format.code == nil {
                Text("Currency unknown").font(.headline)
            } else if short {
                Text("You don’t owe Aite anything.").font(.headline)
            } else {
                Text(elapsedTimeText).font(.headline)
            }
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
