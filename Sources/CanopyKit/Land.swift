import CoreGraphics
import Foundation

extension Art {
  func landscape(_ s: Site) {
    let w = s.width
    let h = s.height
    let u = min(w, h) / 500
    var d = Dice(seed: s.seed)
    let horizon = s.ground(0)
    let cool = s.habitat == .woodland
    wash(0, horizon, cool ? 0x86bcb8 : 0x89cddd, 0xffedbe)
    let sun = w * (0.5 + d.jitter(0.29))
    for i in (0...3).reversed() {
      oval(
        sun, horizon * 0.37, (32 + Double(i) * 12) * u, (32 + Double(i) * 12) * u, 0xfff7cc,
        i == 0 ? 1 : 0.14)
    }
    for _ in 0..<14 {
      let x = w * d.unit()
      let y = horizon * (0.29 + d.jitter(0.24))
      for _ in 0..<6 {
        oval(x + d.jitter(54 * u), y + d.jitter(6 * u), 36 * u, 5 * u, 0xfffce7, 0.35)
      }
    }
    for i in 0..<3 {
      var ridge = [pt(0, horizon)]
      for k in 0...150 {
        let t = Double(k) / 150
        let wave = sin(t * 9 + s.phase + Double(i)) * 0.1 + sin(t * 23 + s.phase) * 0.036
        ridge.append(pt(t * w, horizon * (0.57 + Double(i) * 0.14 + wave + d.jitter(0.016))))
      }
      ridge.append(pt(w, horizon))
      fill(ridge, [0x94bcb2, 0x669f92, 0x448274][i])
    }
    wash(horizon, h, cool ? 0x90b66c : 0xccd983, cool ? 0x477c54 : 0x77aa5e)
    for _ in 0..<135 {
      let x = d.unit() * w
      let z = (0.03 + d.unit() * 0.1) * min(horizon, w * 0.37) * (0.4 + abs(x / w - s.center) * 2)
      oval(x, horizon, z * 1.1, z, d.unit() < 0.5 ? 0x46785a : 0x639258)
    }
    // Irregular drifts follow the boundary of each bed.
    for _ in 0..<28 {
      let t = d.unit()
      let x = d.unit() * w
      let y = s.ground(t)
      let colors = cool ? [0x376746, 0x528146, 0x789351] : [0x669a47, 0x91b54d, 0xdde28b]
      let color = colors[Int(d.unit() * 3)]
      for _ in 0..<18 {
        oval(
          x + d.jitter(0.095 * w), y + d.jitter(16 * u), u * (12 + d.unit() * 32),
          u * (4 + d.unit() * 9), color, 0.33)
      }
      for _ in 0..<32 {
        let a = x + d.jitter(0.094 * w)
        let b = y + d.jitter(16 * u)
        let z = u * (2 + 8 * t) * d.unit()
        fill(
          [
            pt(a, b), pt(a - z * 0.5, b - z), pt(a + z * 0.23, b - z * 0.32), pt(a + z, b - z),
            pt(a + z * 0.4, b),
          ], 0x315f42, 0.51)
        if d.unit() < 0.27 { oval(a, b - z, z * 0.34, z * 0.25, cool ? 0xfff4d6 : 0xffcf67) }
      }
    }
    let steps = (0...90).map { Double($0) / 90 }
    if s.stage >= 1 {
      func edge(_ t: Double, _ sign: Double) -> P {
        pt(s.trail(t) + sign * s.radius(t), s.ground(t))
      }
      let walk = steps.filter { $0 >= (s.stage >= 2 ? 0.37 : 0) }
      fill(walk.map { edge($0, -1) } + walk.reversed().map { edge($0, 1) }, 0xeac58c)
      for _ in 0..<150 {
        let q = edge(
          (s.stage >= 2 ? 0.37 : 0) + d.unit() * (s.stage >= 2 ? 0.63 : 1), d.jitter(0.98))
        oval(q.x, q.y, d.unit() * 6 * u, u, 0xb78e57, 0.32)
      }
    }
    guard s.stage >= 2 else { return }
    let x = s.center * w
    let y = s.ground(0.245)
    let rx = w * s.water
    let ry = (h - horizon) * 0.123
    if s.stage >= 3 {
      func stream(_ t: Double, _ sign: Double) -> P {
        let offset = 0.064 * sin(5 * t + s.phase) * (1 - t)
        return pt(x + w * (offset + sign * (0.009 + t * 0.025)), s.ground(t * 0.24 - 0.04))
      }
      fill(steps.map { stream($0, -1) } + steps.reversed().map { stream($0, 1) }, 0x6bbdb6)
    }
    for k in [1.09, 1.0] {
      var bank: [P] = []
      for t in steps {
        let a = t * Double.pi * 2
        let r = k + 0.08 * sin(3 * a + s.phase) + 0.045 * cos(7 * a)
        bank.append(pt(x + rx * r * cos(a), y + ry * r * sin(a)))
      }
      fill(bank, k > 1 ? 0x99c771 : 0x418c8c)
    }
    for _ in 0..<56 {
      let a = d.jitter(0.9)
      let b = sqrt(1 - a * a)
      oval(x + a * rx, y + d.jitter(ry * b * 0.84), d.unit() * rx * 0.11, 1 * u, 0xabebcf, 0.6)
      if abs(a) > 0.5 {
        let q = pt(x + a * rx, y - b * ry)
        line([q, pt(q.x + d.jitter(5 * u), q.y - (5 + d.unit() * 15) * u)], 2 * u, 0x507037)
      }
    }
    if s.stage >= 4 {
      let cy = y + ry * 0.69
      let r = rx * 0.9
      for rail in [false, true] {
        let arch = (-12...12).map { i -> P in
          let f = Double(i) / 12
          return pt(x + f * r, cy + ry * 0.43 * f * f - (rail ? 15 * u : 0))
        }
        line(arch, (rail ? 3 : 8) * u, 0x804630)
        line(arch.map { pt($0.x, $0.y - 2 * u) }, (rail ? 1 : 3) * u, 0xe6aa65)
        if !rail {
          for i in stride(from: 0, through: 24, by: 4) {
            let a = arch[i]
            line([a, pt(a.x, a.y - 18 * u)], 3 * u, 0x804630)
          }
        }
      }
    }
    if s.stage >= 5 {
      for sign in [-1.0, 1] {
        for j in 0..<10 {
          let a = x + sign * rx * (0.65 + d.jitter(0.17))
          let b = y + ry * d.jitter(0.31)
          oval(a, b, rx * 0.095, ry * 0.12, 0x90bd58)
          if j % 4 == 0 { flower(a, b - 3 * u, 5 * u, 8, 0xfffaea, 0xffbf33) }
        }
      }
    }
  }
}
