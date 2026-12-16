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
  func tree(_ t: Plant, _ x: Double, _ y: Double, _ progress: Double, _ zoom: Double) {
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
    oval(14, 3, 144, 19, 0x244a40, 0.16)
    oval(0, 0, 70, 9, 0x264634, 0.23)
    if t.tier < 2 {
      herb(kind, p, &d)
      return
    }
    if t.tier == 2 {
      shrub(kind, p, &d)
      return
    }
    var buds: [(P, Double, UInt64)] = []
    func branch(_ base: P, _ angle: Double, _ length: Double, _ depth: Int, _ width: Double) {
      let f = clamp((p - Double(depth) * 0.115) * 4.5 + (depth == 0 ? 0.64 : 0))
      let a = angle + d.jitter(0.12)
      let tip = pt(base.x + sin(a) * length * f, base.y - cos(a) * length * f)
      let bend = d.jitter(length * 0.17) * f
      let mid = pt((base.x + tip.x) / 2 + bend, (base.y + tip.y) / 2)
      let w = width * (0.38 + 0.62 * p)
      func side(_ q: P, _ v: Double) -> P { pt(q.x + cos(a) * v, q.y + sin(a) * v) }
      if f > 0 {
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
      buds.append((tip, bloom, d.seed))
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
    branch(.zero, d.jitter(0.16), trunk, 0, kind == .oak ? 24 : 15)
    for (q, b, s) in buds.sorted(by: { $0.0.y > $1.0.y }) where b > 0 {
      var r = Dice(seed: s)
      let radius = (30 + r.jitter(11)) * b
      let n = radius * (kind == .willow ? 0.78 : 1)
      for i in 0..<39 {
        let a = r.unit() * 6.283
        let u = sqrt(r.unit())
        let dx = cos(a) * u
        let dy = sin(a) * u
        let layer = min(4, max(0, Int(1.6 - dy - dx * 0.45 + r.jitter(1.25) + (i > 30 ? 0.9 : 0))))
        let sz = n * (i < 12 ? 0.61 : 0.22 + r.jitter(0.12))
        let xx = q.x + dx * n * 1.28
        let yy = q.y + dy * n
        let color = kind == .redbud && p < 0.78 ? 0x568954 : palette[layer]
        let flat = kind == .dogwood || kind == .willow
        oval(xx, yy, sz, sz * (flat ? 0.54 : 0.86), color)
        if i == 37 && p > 0.75 {
          let bloom = clamp((p - 0.75) * 4)
          switch kind {
          case .willow: oval(xx, yy, 4 * bloom, 11 * bloom, 0xffedb4)
          case .magnolia: flower(xx, yy, 15 * bloom, 8, 0xfff6dd, 0xffc852)
          case .dogwood: flower(xx, yy, 12 * bloom, 4, 0xfffcf3, 0xaaac45)
          case .redbud: flower(xx, yy, 9 * bloom, 5, 0xffb6db, 0xb22a77)
          default: break
          }
        }
      }
    }
  }
}
