import Foundation

extension Plant {
  // The opacity mask centers even sparse specimens. Preserve a growth signal after
  // fitting the mask, inside the existing duration-dependent frame.
  var iconExtent: CGFloat {
    growth == 1 ? 0.90 : 0.34 + 0.42 * growth
  }
}

struct Growth {
  let progress: Double
  init(_ progress: Double) { self.progress = progress }

  // Keep buds closed right up to the target, even when a rounded display says 100%.
  var mature: Bool { progress == 1 }
  var stem: Double { clamp((progress - 0.2) / 0.5) }
  var bud: Double { clamp((progress - 0.55) / 0.3) }
  var flush: Double { clamp((progress - 0.8) / 0.2) }
}
