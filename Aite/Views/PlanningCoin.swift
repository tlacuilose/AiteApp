import SwiftUI

/// A sprout stamped inside a double rim. The accompanying text supplies the unit.
struct PlanningCoin: View {
    @ScaledMetric private var diameter: CGFloat

    init(size: CGFloat = 18) {
        _diameter = ScaledMetric(wrappedValue: size)
    }

    var body: some View {
        let ink = Color(red: 0.32, green: 0.18, blue: 0.03)
        Circle()
            .fill(LinearGradient(colors: [Color(red: 1, green: 0.95, blue: 0.58),
                                          Color(red: 1, green: 0.67, blue: 0.15)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Circle().strokeBorder(ink, lineWidth: diameter * 0.05))
            .overlay(Circle().inset(by: diameter * 0.115).stroke(ink, lineWidth: diameter * 0.04))
            .overlay {
                Path { path in
                    path.move(to: CGPoint(x: 47, y: 76))
                    path.addLine(to: CGPoint(x: 45, y: 59))
                    path.addQuadCurve(to: CGPoint(x: 24, y: 37), control: CGPoint(x: 26, y: 58))
                    path.addQuadCurve(to: CGPoint(x: 47, y: 49), control: CGPoint(x: 42, y: 36))
                    path.addQuadCurve(to: CGPoint(x: 75, y: 25), control: CGPoint(x: 50, y: 27))
                    path.addQuadCurve(to: CGPoint(x: 54, y: 55), control: CGPoint(x: 76, y: 49))
                    path.addLine(to: CGPoint(x: 56, y: 76))
                    path.closeSubpath()
                }
                .applying(CGAffineTransform(scaleX: diameter / 100, y: diameter / 100))
                .fill(ink)
            }
            .frame(width: diameter, height: diameter)
            .accessibilityHidden(true)
    }
}

struct CoinAmount: View {
    let amount: Double
    var compact = false
    @Environment(\.locale) private var locale

    var body: some View {
        let format = MoneyInputFormat(locale: locale)
        HStack(spacing: 5) {
            PlanningCoin()
            Text(verbatim: compact ? format.digits(amount) : format.display(amount))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityLabel(Text(verbatim: format.display(amount)))
        }
    }
}

struct CoinExplanation: View {
    var body: some View {
        Text("Coins are for planning only. You can’t buy, exchange, transfer or redeem them. They have no cash value. Aite handles no funds and offers no loans or payouts.")
    }
}
