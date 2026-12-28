import CoreGraphics
import Foundation

// SplitMix64. Rendering never depends on Swift's randomized Hasher.
struct Dice {
  var seed: UInt64
  mutating func unit() -> Double { Double(next() >> 11) / 9_007_199_254_740_992 }
  mutating func next() -> UInt64 {
    seed &+= 0x9e37_79b9_7f4a_7c15
    var n = seed
    n = (n ^ (n >> 30)) &* 0xbf58_476d_1ce4_e5b9
    n = (n ^ (n >> 27)) &* 0x94d0_49bb_1331_11eb
    return n ^ (n >> 31)
  }
  mutating func jitter(_ scale: Double) -> Double { (unit() * 2 - 1) * scale }
}

typealias P = CGPoint
func pt(_ x: Double, _ y: Double) -> P { P(x: x, y: y) }
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func rgb(_ hex: Int, _ alpha: Double = 1) -> CGColor {
  CGColor(
    red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
    blue: Double(hex & 255) / 255, alpha: alpha)
}

struct Art {
  let c: CGContext
  func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Int, _ a: Double = 1) {
    c.setFillColor(rgb(color, a))
    c.fillEllipse(in: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h))
  }
  func fill(_ points: [P], _ color: Int, _ a: Double = 1) {
    c.beginPath()
    c.addLines(between: points)
    c.closePath()
    c.setFillColor(rgb(color, a))
    c.fillPath()
  }
  func wash(_ y: Double, _ end: Double, _ top: Int, _ bottom: Int) {
    let g = CGGradient(
      colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(top), rgb(bottom)] as CFArray,
      locations: nil)!
    c.drawLinearGradient(g, start: pt(0, y), end: pt(0, end), options: [])
  }
  func tree(
    _ t: Plant, _ x: Double, _ y: Double, _ progress: Double, _ zoom: Double,
    gardenRise: Double? = nil, reach: Double = 1, lean: Double = 0, frameWidth: Double = 0,
    sightline: CGRect = .zero, shadow: Bool = true
  ) {
    var d = Dice(seed: t.id)
    let p = clamp(progress)
    let kind = t.species
    let spreadBase: Double
    let trunk: Double
    let palette: [Int]
    switch kind {
    case .redbud:
      (spreadBase, trunk) = (0.72, 101)
      palette = [0x8b2d62, 0xb83879, 0xdf539a, 0xf981bd, 0xffc2da]
    case .dogwood:
      (spreadBase, trunk) = (0.83, 102)
      palette = [0x305635, 0x508443, 0x83ac48, 0xafcb66, 0xd6e888]
    case .willow:
      (spreadBase, trunk) = (0.88, 94)
      palette = [0x385e42, 0x679053, 0x93ad61, 0xb9cf87, 0xe0e7aa]
    case .oak:
      (spreadBase, trunk) = (0.76, 112)
      palette = [0x193e32, 0x235c32, 0x498642, 0x7aa745, 0xacbf54]
    case .magnolia:
      (spreadBase, trunk) = (0.52, 109)
      palette = [0x12382d, 0x195442, 0x35755b, 0x5d9562, 0xa9bc69]
    default:
      (spreadBase, trunk) = (0.38, 111)
      palette = [0x294332, 0x33623e, 0x528346, 0x72a846, 0x98ba54]
    }
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: x, y: y)
    let scale = zoom * t.size * (0.46 + 0.54 * sqrt(p))
    c.scaleBy(x: scale, y: scale)
    if shadow {
      oval(14, 3, 144, 19, 0x244a40, 0.16)
      oval(0, 0, 70, 9, 0x264634, 0.23)
    }
    if t.tier < 3 { c.scaleBy(x: 1, y: gardenRise ?? 1) }
    if t.tier < 2 {
      herb(kind, p, &d)
      return
    }
    if t.tier == 2 {
      shrub(kind, p, &d)
      return
    }
    // Measure this seed's mature skeleton before projecting the live branches.
    // This keeps the height target independent of fork angles or available space.
    var measuring = gardenRise != nil
    var leader = 0.0
    var verticalScale = 1.0
    let margin = 82 * sqrt(reach) + 0.036 * (gardenRise ?? 0) * kind.drawingHeight
    func lateral(_ value: Double, at level: Double) -> Double {
      guard frameWidth > 0 else { return value }
      var available = value < 0 ? x : frameWidth - x
      // Low branches turn away from the water. High branches can cross
      // the same horizontal position without hiding the deck.
      if !sightline.isEmpty && (sightline.midX - x) * value > 0 {
        let gap = abs(sightline.midX - x) - sightline.width / 2
        let distance = max(sightline.minY - level, level - sightline.maxY, 0)
        available = min(available, gap + max(0, distance - margin * scale * 0.55) * 1.4)
      }
      let room = max(12, available / scale - margin)
      let excess = abs(value) - room * 0.7
      guard excess > 0 else { return value }
      let eased = room * (0.7 + 0.3 * tanh(excess / (room * 0.3)))
      return value < 0 ? -eased : eased
    }
    let stage = Growth(p)
    let earlyBloom = kind == .willow || kind == .redbud
    var clusters: [P] = []
    var buds: [(P, Double, UInt64)] = []
    func branch(_ base: P, _ angle: Double, _ length: Double, _ depth: Int, _ width: Double) {
      let f = measuring ? 1 : clamp((p - Double(depth) * 0.115) * 4.5 + (depth == 0 ? 0.64 : 0))
      let a = angle + d.jitter(0.12)
      // Raise the first fork and give canopy leaders longer vertical growth.
      // Lateral spread and leaf sizes remain independent of the tree height.
      let tall = gardenRise != nil && t.tier == 4
      let oak = kind == .oak
      let vertical = depth == 0 ? (oak ? 1.52 : 1.86) : (oak ? 1.51 : 1.39)
      let rise = (tall ? vertical : 1) * (gardenRise ?? 1)
      // Outward scaffolds flatten before the terminal branches turn up.
      // Avoid long pendant tips below the crown in a narrow growing space.
      let lift = tall ? max(depth < 3 ? 0.34 : 0.04, cos(a)) : cos(a)
      let dy = lift * length * f * rise * verticalScale
      let tip = pt(
        lateral(base.x + sin(a) * length * f * reach + dy * lean, at: y + (base.y - dy) * scale),
        base.y - dy)
      if measuring && depth == 5 { leader = max(leader, -tip.y) }
      let bend = d.jitter(length * 0.17) * f
      let mid = pt((base.x + tip.x) / 2 + bend, (base.y + tip.y) / 2)
      let girth = tall ? (oak ? 1.07 : 1.32) * sqrt(max(1, gardenRise ?? 1)) : 1
      let w = width * (0.38 + 0.62 * p) * girth
      func side(_ q: P, _ v: Double) -> P { pt(q.x + cos(a) * v, q.y + sin(a) * v) }
      if !measuring && f > 0 {
        c.beginPath()
        c.move(to: side(base, -w))
        c.addQuadCurve(to: side(tip, -w * 0.58), control: side(mid, -w * 0.7))
        c.addLine(to: side(tip, w * 0.58))
        c.addQuadCurve(to: side(base, w), control: side(mid, w * 0.7))
        c.setFillColor(rgb(0x583f3c))
        c.fillPath()
        fill(
          [side(base, -w), side(mid, -w * 0.3), side(tip, -w * 0.5), side(mid, -w * 0.75)],
          0xaf7350, 0.65)
      }
      let bloom =
        depth == 5 ? clamp((p - 0.575) * 4) : clamp(1 - abs(p - 0.115 * Double(depth)) * 6)
      if !measuring {
        if depth == 4 && stage.flush > 0 { clusters.append(tip) }
        let interior = tall && (depth == 3 || depth == 4) ? clamp((p - 0.6) * 3) * 0.78 : 0
        buds.append((tip, max(bloom, interior), d.seed))
      }
      guard depth < 5 else { return }
      let spread = spreadBase + d.jitter(0.16)
      for direction in [-1.0, 1.0] {
        branch(
          tip, a * 0.72 + spread * direction, length * (0.73 + d.jitter(0.09)), depth + 1,
          width * 0.62)
      }
      if depth == 0 || depth == 2 {
        branch(tip, a * 0.4, length * 0.83, depth + 1, width * 0.66)
      }
    }
    if let gardenRise {
      branch(.zero, d.jitter(0.16), trunk, 0, kind == .oak ? 24 : 15)
      verticalScale = max(1, kind.drawingHeight * gardenRise - 42 * sqrt(reach)) / max(1, leader)
      measuring = false
      d = Dice(seed: t.id)
    }
    branch(.zero, d.jitter(0.16), trunk, 0, kind == .oak ? 24 : 15)
    for (q, b, s) in buds.sorted(by: { $0.0.y > $1.0.y }) where b > 0 {
      var r = Dice(seed: s)
      // Expose the first alder forks before its narrow crown fills in.
      let youngAlder = kind == .alder ? 1 - 0.43 * clamp(1 - abs(p - 0.45) / 0.2) : 1
      let thinning = earlyBloom ? 1 - 0.68 * stage.flush : youngAlder
      let radius = (30 + r.jitter(11)) * b * thinning
      let n = radius * (kind == .willow ? 0.78 : 1) * sqrt(reach)
      for i in 0..<39 {
        let a = r.unit() * 6.283
        let u = sqrt(r.unit())
        let dx = cos(a) * u
        let dy = sin(a) * u
        let layer = min(4, max(0, Int(1.6 - dy - dx * 0.45 + r.jitter(1.25) + (i > 30 ? 0.9 : 0))))
        let sz = n * (i < 12 ? 0.61 : 0.22 + r.jitter(0.12))
        let xx = q.x + dx * n * 1.28
        let yy = q.y + dy * n
        let color = kind == .redbud && !stage.mature ? 0x568954 : palette[layer]
        let flat = kind == .dogwood || kind == .willow
        oval(xx, yy, sz, sz * (flat ? 0.54 : 0.86), color)
      }
    }
    // Show the reproductive structures over the foliage, at actual branch joints.
    for (index, q) in clusters.enumerated() where earlyBloom || index.isMultiple(of: 3) {
      c.saveGState()
      c.translateBy(x: q.x, y: q.y)
      let size = stage.flush * sqrt(reach)
      c.scaleBy(x: size, y: size)
      if stage.mature {
        switch kind {
        case .willow:
          oval(0, -12, 15, 25, 0x705746)
          oval(0, -14, 10, 20, 0xffedbb)
        case .magnolia: flower(0, 0, 29, 8, 0xfff6dd, 0xffc852)
        case .dogwood: flower(0, 0, 28, 4, 0xfffcf3, 0xaaac45)
        case .redbud:
          flower(-8, 4, 19, 5, 0xda367c, 0x942157)
          flower(8, -4, 15, 5, 0xff93ca, 0xb22a77)
        case .oak:
          oval(0, 10, 16, 21, 0xf3b457)
          oval(0, -2, 17, 8, 0x713e27)
        case .alder:
          for x in [-8.0, 8] { oval(x, 18, 8, 29, 0xf2b14c) }
          oval(17, -4, 10, 14, 0x623e31)
        default: break
        }
      } else {
        oval(0, 0, 8, 12, kind == .redbud ? 0xa72560 : 0xcdbe74)
      }
      c.restoreGState()
    }
  }
}
