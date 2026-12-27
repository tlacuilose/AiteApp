import CoreGraphics
import Foundation

extension Site {
  // Identical seeded stems for painting and flower contact planning.
  func borderGeometry(bed: (Double, Double, Double) -> Void, stem: (P, P, Double, Int) -> Void) {
    let s = self
    let meadow = s.features.contains(.wildflowers)
    let reserve = s.features.contains(.sanctuary)
    guard meadow || s.features.contains(.ferns) || reserve else { return }
    var d = Dice(seed: s.seed &+ 774)
    let u = min(s.width, s.height) / 400
    // Root the small drifts outside the widest future shoreline. The path and
    // water are painted above soil texture, never across an upright object.
    for _ in 0..<(reserve ? 70 : 34) {
      let t = 0.08 + d.unit() * 0.84
      let side = d.unit() < 0.5 ? -1.0 : 1.0
      let reach = s.features.contains(.pond) && t < s.deckLanding ? 0.29 : 0.08
      let x = s.walkCenter(t) + side * (s.radius(t) + (reach + d.unit() * 0.25) * s.width)
      let y = s.ground(t)
      let z = u * (0.45 + t)
      guard x > z * 16, x < s.width - z * 16 else { continue }
      bed(x, y, z)
      for i in 0..<7 {
        let a = x + d.jitter(10 * z)
        let b = y + d.jitter(2 * z)
        let tip = pt(a + d.jitter(4 * z), b - z * (2 + d.unit() * 5))
        stem(pt(a, b), tip, z, i)
      }
    }
  }
}

extension Art {
  func border(_ s: Site) {
    s.borderGeometry { x, y, z in
      oval(x, y, z * 15, z * 2.5, 0x426833, 0.2)
    } stem: { base, tip, z, i in
      if s.features.contains(.wildflowers) {
        line([base, tip], z * 0.7, 0x638736)
        oval(tip.x, tip.y, 1.6 * z, 1.1 * z, [0xfff3c4, 0xe6a1a5, 0xffce47][i % 3])
      } else {
        fill(
          [pt(base.x - z, base.y), tip, pt(base.x + z, base.y)], i % 2 == 0 ? 0x426e48 : 0x88ae51)
      }
    }
  }

  // The caller clips the entire surface to the same path used by the root mask.
  func paving(_ s: Site) {
    var t = 1.0
    while t > s.walkStart {
      let next = max(s.walkStart, t - 0.012 - 0.048 * t * t)
      let split = 0.22 * sin(t * 103 + s.phase)
      for (a, b) in [(-1.1, split - 0.025), (split + 0.025, 1.1)] {
        func point(_ depth: Double, _ offset: Double) -> P {
          pt(s.walkCenter(depth) + offset * s.radius(depth), s.ground(depth))
        }
        let top = next + (t - next) * 0.08
        fill([point(top, a), point(top, b), point(t, b), point(t, a)], a < 0 ? 0xbfae92 : 0xcdbd9e)
      }
      t = next
    }
  }

  // Short spurs join a doorway to the path. End inside the main walk so the
  // continuous paving covers the junction, including on a bend.
  func approaches(_ s: Site, _ plan: ScenePlan) {
    c.setFillColor(rgb(s.features.contains(.stonePath) ? 0xc9b898 : 0xeac58c))
    for approach in plan.approaches { c.fill(approach) }
  }

  func structure(_ item: ScenePlan.Accent) {
    c.saveGState()
    defer { c.restoreGState() }
    c.translateBy(x: item.x, y: item.y)
    c.scaleBy(x: item.scale, y: item.scale)
    let r = item.bounds.width / item.scale / 2 - 2
    oval(0, 0, r, min(4, r * 0.28), 0x294534, 0.29)
    func beam(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ w: Double = 3) {
      line([pt(x, y), pt(a, b)], w, 0x674636)
      line([pt(x, y - 0.5), pt(a, b - 0.5)], w * 0.45, 0xd1a576)
    }
    if item.kind != .lanterns && item.kind != .bench {
      for side in [-1.0, 1] {
        oval(side * (r - 7), -1, 6, 3, 0x47693a)
        oval(side * (r - 9), -3, 4, 3, 0x79923b)
      }
    }
    switch item.kind {
    case .bench:
      for x in [-14.0, 14] { beam(x, 0, x, -17) }
      for y in [-16.0, -12, -7] { beam(-18, y, 18, y) }
      fill([pt(-18, -10), pt(18, -10), pt(20, -7), pt(-20, -7)], 0xdfb576)
    case .lanterns:
      beam(0, 0, 0, -19)
      oval(0, -17, 4, 5, 0xffda80)
      fill([pt(-6, -20), pt(0, -25), pt(6, -20)], 0x3e584b)
      beam(-4, -12, 4, -12, 2)
    case .glasshouse:
      let edge = [
        pt(-40, 0), pt(-40, -27), pt(-23, -36), pt(-14, -36), pt(0, -51),
        pt(14, -36), pt(23, -36), pt(40, -27), pt(40, 0),
      ]
      fill(edge, 0x94c8b6, 0.94)
      for x in stride(from: -36.0, through: 36, by: 6) {
        oval(x, -9, 3.7, 8 + 3 * sin(x), 0x347761, 0.55)
        line([pt(x, 0), pt(x, -27), pt(x * 0.6, -35)], 1.2, 0xf6ebc7)
      }
      line(edge, 2, 0xfff2cf)
      for y in [-27.0, -17, -2] { line([pt(-40, y), pt(40, y)], 2, 0xe3ddbb) }
      fill([pt(-7, 0), pt(-7, -18), pt(0, -23), pt(7, -18), pt(7, 0)], 0x366258)
      line([pt(-7, 0), pt(-7, -18), pt(0, -23), pt(7, -18), pt(7, 0)], 2, 0xffedc4)
    case .arbor, .pavilion:
      for x in [-19.0, 19] { beam(x, 0, x, -32, 4) }
      beam(-25, -31, 25, -31, 4)
      if item.kind == .pavilion {
        fill([pt(-33, -30), pt(-12, -40), pt(0, -47), pt(12, -40), pt(33, -30)], 0x38564d)
        beam(-32, -30, 32, -30)
        for x in [-24.0, -12, 0, 12, 24] { line([pt(0, -46), pt(x, -31)], 0.8, 0x678078) }
        beam(-22, -2, 22, -2, 4)
        for x in [-11.0, 11] { beam(x, -3, x, -29, 2) }
        beam(-19, -9, 19, -9)
      } else {
        for i in -5...5 {
          let x = Double(i) * 4.5
          let y = -34 + sin(x) * 2
          oval(x, y, 5, 6, i % 2 == 0 ? 0x466734 : 0x699342)
          flower(x, y - 1, 3, 5, 0xffa4ac, 0xffe7ae)
        }
      }
    default: break
    }
  }

  func cascade(_ s: Site) {
    c.saveGState()
    defer { c.restoreGState() }
    c.addPath(s.stream)
    c.clip()
    for i in 1...4 {
      let f = Double(i) * 0.125
      let x = s.width * (s.center + 0.064 * sin(f * 5 + s.phase) * (1 - f))
      let y = s.ground(f * s.pondCenter)
      oval(x, y, s.width * 0.025, 1.5, 0x458e91)
      oval(x, y + 1, s.width * 0.019, 1, 0xe4fcde)
    }
  }

  func deck(_ s: Site) {
    let u = min(s.width, s.height) / 400
    let p = s.deckPoint
    let shadow = [p(0, -1), p(1, -1), p(1, 1), p(0, 1)].map { pt($0.x, $0.y + 3 * u) }
    fill(shadow, 0x1e463c, 0.36)
    for i in (0..<10).reversed() {
      let t = Double(i) / 10
      fill(
        [p(t, -1), p(t + 0.1, -1), p(t + 0.1, 1), p(t, 1)],
        i.isMultiple(of: 2) ? 0xc48c58 : 0xd8a66b)
      line([p(t, -1), p(t, 1)], 0.7 * u, 0x92573a)
    }
    // Leave the near edge open and place the guardrail around the viewing end.
    for side in [-1.0, 1] {
      var rail: [P] = []
      for i in 0...3 {
        let a = p(Double(i) / 3, side)
        let top = pt(a.x, a.y - 9 * u)
        line([a, top], 2.5 * u, 0x724631)
        oval(top.x, top.y, 1.5 * u, u, 0xe6b779)
        rail.append(top)
      }
      line(rail, 1.7 * u, 0x754937)
      line(rail.map { pt($0.x, $0.y - u) }, 0.9 * u, 0xf6cc8b)
    }
    line([-1.0, 1].map { pt(p(1, $0).x, p(1, $0).y - 9 * u) }, 1.8 * u, 0x744634)
  }

  func fish(_ s: Site, frame: MotionFrame) {
    let t = frame.time ?? 0
    let rx = s.width * s.water
    let ry = s.ground(s.pondDepth) - s.ground(0)
    for i in 0..<3 {
      let lane = Double(i)
      let angle = lane * 2.1 + frame.phase + t * (0.16 + 0.037 * lane)
      let a = rx * (0.26 + lane * 0.105)
      let b = ry * (0.22 + lane * 0.19)
      let r = rx * 0.043
      c.saveGState()
      c.translateBy(
        x: s.width * s.center + a * sin(angle), y: s.ground(s.pondCenter) + b * cos(angle))
      c.rotate(by: atan2(-b * sin(angle), a * cos(angle)))
      let tail = r * 0.29 * sin(t * 5 + lane)
      fill(
        [pt(-r * 0.6, 0), pt(-r * 1.5, tail - r * 0.5), pt(-r * 1.5, tail + r * 0.5)], 0xffac60, 0.8
      )
      oval(0, 0, r, r * 0.42, 0xffbf73, 0.8)
      c.restoreGState()
    }
  }

  func wildlife(_ plan: ScenePlan, frame: MotionFrame) {
    guard frame.light.night < 1 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    let hasBird = plan.visitors.contains { $0.kind == .birds }
    for item in plan.visitors {
      let pose = frame.pose(item, hasBird: hasBird)
      guard pose.opacity > 0 else { continue }
      c.setAlpha(pose.opacity)
      let u = item.scale
      let x = pose.x
      let y = pose.y
      let flap = pose.flap
      for sign in [-1.0, 1] {
        if item.kind == .birds {
          line(
            [pt(x, y), pt(x + sign * 3 * u, y - u * 2), pt(x + sign * 7 * u, y + flap * 3 * u)],
            1.5 * u, 0x344946)
        } else if item.kind == .dragonflies {
          oval(x + sign * 3 * u, y + flap * u, 3 * u, u, 0xeafffa, 0.84)
        } else {
          let wing = (2.2 + flap) * u
          oval(x + sign * wing, y - u, wing, 3.5 * u, 0x6c432d)
          oval(x + sign * wing, y - u, wing * 0.76, 2.7 * u, 0xffaf43)
          oval(x + sign * wing, y + 2 * u, wing * 0.63, 1.9 * u, 0xe88830)
        }
      }
      if item.kind != .birds { line([pt(x, y - 3 * u), pt(x, y + 3 * u)], 1.3 * u, 0x364a39) }
    }
  }
}
