import CoreGraphics
import Foundation

extension Art {
  func terrain(_ plan: ScenePlan) {
    let s = plan.site
    let w = s.width
    let h = s.height
    let u = min(w, h) / 500
    var d = Dice(seed: s.seed &+ 91)
    let horizon = s.ground(0)
    let cool = s.habitat == .woodland
    let wet = s.habitat == .bank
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
    wash(
      horizon, h, cool ? 0x90b66c : wet ? 0xa8cd8a : 0xccd983,
      cool ? 0x477c54 : wet ? 0x508d69 : 0x77aa5e)
    // Give the hedge its own random stream so surface details cannot move it.
    var hedge = Dice(seed: s.seed &+ 92)
    c.saveGState()
    c.clip(to: CGRect(x: 0, y: horizon, width: w, height: h - horizon))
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
    border(s)
    approaches(s, plan)
    if s.features.contains(.path) {
      c.saveGState()
      c.addPath(s.walk)
      c.clip()
      c.setFillColor(rgb(0xeac58c))
      c.fill(CGRect(x: 0, y: horizon, width: w, height: h - horizon))
      for _ in 0..<150 {
        let t = s.walkStart + d.unit() * (1 - s.walkStart)
        let x = s.walkCenter(t) + d.jitter(s.radius(t))
        oval(x, s.ground(t), d.unit() * 6 * u, u, 0xb78e57, 0.32)
      }
      if s.features.contains(.stonePath) { paving(s) }
      c.restoreGState()
    }
    // Lay down the bank first. The incoming stream crosses the rim continuously
    // and terminates beneath the pond water, without a green seam at its mouth.
    if s.features.contains(.pond) {
      c.addPath(s.pond(1.09))
      c.setFillColor(rgb(0x99c771))
      c.fillPath()
    }
    if s.features.contains(.stream) {
      c.addPath(s.stream)
      c.setFillColor(rgb(0x6bbdb6))
      c.fillPath()
      if s.features.contains(.cascade) { cascade(s) }
    }
    c.restoreGState()

    // Vertical silhouettes occlude every ground surface. A low continuous
    // understory covers gaps between crowns even on extremely wide sites.
    let depth = min(horizon, w * 0.37) * 0.035
    c.setFillColor(rgb(0x46785a))
    c.fill(CGRect(x: 0, y: horizon - depth, width: w, height: depth * 2))
    for _ in 0..<135 {
      let x = hedge.unit() * w
      let z =
        (0.03 + hedge.unit() * 0.1) * min(horizon, w * 0.37) * (0.4 + abs(x / w - s.center) * 2)
      let y = horizon + hedge.jitter(depth * 0.6)
      let color = hedge.unit() < 0.5 ? 0x46785a : 0x639258
      oval(x, y, z * 1.1, z, color)
      oval(x + z * 0.8, y + z * 0.2, z * 0.65, z * 0.6, color)
    }
    guard s.features.contains(.pond) else { return }
    c.addPath(s.pond())
    c.setFillColor(rgb(0x418c8c))
    c.fillPath()
  }

  // Surface effects are confined to the water. Reeds, lilies and the deck
  // are drawn afterwards, including in the live SwiftUI renderer.
  func pondDetails(_ s: Site, frame: MotionFrame) {
    guard s.features.contains(.pond) else { return }
    let u = min(s.width, s.height) / 500
    let x = s.center * s.width
    let y = s.ground(s.pondCenter)
    let rx = s.width * s.water
    let ry = s.ground(s.pondDepth) - s.ground(0)
    var d = Dice(seed: s.seed &+ 93)
    // Keep moving foam on the exposed falls, downstream of the hedge
    // and upstream of the irregular pond rim.
    if let t = frame.time, s.features.contains(.cascade), !frame.economical {
      c.saveGState()
      c.addPath(s.stream)
      c.clip()
      let depth = min(s.ground(0), s.width * 0.37)
      for i in 1...4 {
        let v = (t * 0.55 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
        let f = Double(i) * 0.125 + v * 0.06
        let a = s.width * (s.center + 0.064 * sin(f * 5 + s.phase) * (1 - f))
        let b = s.ground(f * s.pondCenter)
        guard b > s.ground(0) + depth * 0.2 + u, b < y - ry * 1.16 - u else { continue }
        oval(a, b, 5 * u, u, 0xe4fcde, 0.68 * sin(v * .pi))
      }
      c.restoreGState()
    }
    var reeds: [[P]] = []
    c.saveGState()
    c.addPath(s.pond())
    c.clip()
    for _ in 0..<56 {
      let a = d.jitter(0.9)
      let b = sqrt(1 - a * a)
      oval(x + a * rx, y + d.jitter(ry * b * 0.84), d.unit() * rx * 0.11, 1 * u, 0xabebcf, 0.6)
      if abs(a) > 0.5 {
        let q = s.shore(angle: -acos(a))
        reeds.append([q, pt(q.x + d.jitter(5 * u), q.y - (5 + d.unit() * 15) * u)])
      }
    }
    if s.features.contains(.fish) { fish(s, frame: frame) }
    if let t = frame.time {
      for i in 0..<(frame.economical ? 1 : 2) {
        let phase = (t + frame.phase + Double(i) * 4.6).truncatingRemainder(dividingBy: 9.2)
        guard phase < 3.5 else { continue }
        let f = phase / 3.5
        let a = x + (i == 0 ? -0.33 : 0.27) * rx
        let b = y + (i == 0 ? 0.21 : -0.29) * ry
        let w = rx * 0.21 * f
        let h = ry * 0.16 * f
        c.setStrokeColor(rgb(0xfffbd0, 0.67 * sin(f * .pi)))
        c.setLineWidth(u)
        c.strokeEllipse(in: CGRect(x: a - w, y: b - h, width: 2 * w, height: 2 * h))
      }
    }
    if s.features.contains(.waterLilies) {
      for sign in [-1.0, 1] {
        for j in 0..<10 {
          let a = x + sign * rx * (0.60 + d.jitter(0.11))
          let b = y + ry * d.jitter(0.23)
          oval(a, b, rx * 0.095, ry * 0.12, 0x90bd58)
          if j % 4 == 0 { flower(a, b - 3 * u, min(5 * u, 0.11 * rx), 8, 0xfffaea, 0xffbf33) }
        }
      }
    }
    c.restoreGState()
    for reed in reeds { line(reed, 2 * u, 0x507037) }
    if s.features.contains(.viewingDeck) { deck(s) }
  }
}
