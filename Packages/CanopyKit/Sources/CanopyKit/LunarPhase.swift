import CoreGraphics
import Foundation

struct LunarPhase {
  // Progression from new through full and back to new, in radians.
  let angle: Double
  var illuminated: Double { (1 - cos(angle)) / 2 }
  var waxing: Bool { angle < .pi }

  init(_ date: Date) {
    // Meeus, Astronomical Algorithms, ch. 48, low-precision phase angle.
    // Use elapsed Julian centuries from J2000, independent of the local sky clock.
    let t = (date.timeIntervalSince1970 - 946_728_000) / (86_400 * 36_525)
    let radians = Double.pi / 180
    let elongation = (297.8501921 + 445267.1114034 * t) * radians
    let sun = (357.5291092 + 35999.0502909 * t) * radians
    let moon = (134.9633964 + 477198.8675055 * t) * radians
    let correction =
      6.289 * sin(moon) - 2.100 * sin(sun)
      + 1.274 * sin(2 * elongation - moon) + 0.658 * sin(2 * elongation)
      + 0.214 * sin(2 * moon) + 0.110 * sin(elongation)
    let turns = (elongation + correction * radians) / (2 * .pi)
    angle = (turns - floor(turns)) * 2 * .pi
  }

  func name(_ text: GuideLanguage) -> String {
    switch Int((angle * 4 / .pi).rounded()) % 8 {
    case 0: return text("New moon")
    case 1: return text("Waxing crescent")
    case 2: return text("First quarter")
    case 3: return text("Waxing gibbous")
    case 4: return text("Full moon")
    case 5: return text("Waning gibbous")
    case 6: return text("Last quarter")
    default: return text("Waning crescent")
    }
  }

  // Trace the outer limb and return along the projected semicircle separating
  // day and night. Use a fixed north-up orientation, with waxing on the right.
  func litPath(radius: Double) -> CGPath {
    let path = CGMutablePath()
    let side = waxing ? radius : -radius
    path.addArc(
      center: .zero, radius: 1, startAngle: -.pi / 2, endAngle: .pi / 2,
      clockwise: false, transform: CGAffineTransform(scaleX: side, y: radius))
    path.addArc(
      center: .zero, radius: 1, startAngle: .pi / 2, endAngle: -.pi / 2,
      clockwise: true, transform: CGAffineTransform(scaleX: side * cos(angle), y: radius))
    path.closeSubpath()
    return path
  }
}
