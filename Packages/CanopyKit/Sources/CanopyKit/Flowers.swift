import CoreGraphics
import Foundation

extension Art {
  func line(_ points: [P], _ width: Double, _ color: Int) {
    c.beginPath()
    c.addLines(between: points)
    c.setStrokeColor(rgb(color))
    c.setLineWidth(width)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.strokePath()
  }
  func petal(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: Double, _ color: Int) {
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.rotate(by: a)
    oval(0, -h, w, h, color)
    c.restoreGState()
  }
  func flower(_ x: Double, _ y: Double, _ r: Double, _ petals: Int, _ color: Int, _ core: Int) {
    for k in 0..<petals {
      petal(x, y, r * 0.36, r * 0.55, Double(k) * 6.283 / Double(petals), color)
    }
    oval(x, y, r * 0.31, r * 0.31, core)
  }
  func herb(_ kind: Species, _ p: Double, _ d: inout Dice) {
    let stage = Growth(p)
    let growth = 0.4 + 0.6 * p
    for i in -8...8 {
      let a = Double(i) * 0.105 + d.jitter(0.065)
      let h = ((kind == .iris ? 267.0 : 172.0) + d.jitter(55)) * growth
      guard abs(i) <= 1 + Int(7 * min(1, p / 0.6)) else { continue }
      let x = Double(i) * 10
      let color = i % 2 == 0 ? 0x286844 : 0x74a846
      switch kind {
      case .marigold:
        let tip = pt(x + sin(a) * h, -cos(a) * h * 0.7)
        line([pt(x, 0), tip], 10, color)
        oval(tip.x, tip.y, 47 * growth, 39 * growth, color)
      case .heart, .coneflower:
        let tip = pt(x + sin(a) * h * 0.6, -cos(a) * h * 0.6)
        line([pt(x, 0), tip], 9, color)
        if kind == .heart {
          for delta in [-0.75, 0, 0.75] {
            petal(tip.x, tip.y, 18 * growth, 34 * growth, a + delta, color)
          }
        } else {
          petal(tip.x, tip.y, 26 * growth, 49 * growth, a, color)
        }
      default:
        let w = kind == .iris ? 21.0 : 12.0
        fill([pt(x - w, 0), pt(x + sin(a) * h, -cos(a) * h), pt(x + w, 0)], color)
      }
    }
    for i in -2...2 {
      let x = Double(i) * (kind == .heart ? 56 : 86) + d.jitter(14)
      let y = -(338 - abs(x) * 0.56 + d.jitter(28)) * growth * stage.stem
      let b = 1 + d.jitter(0.09)
      guard stage.stem > 0, abs(i) <= Int(stage.stem * 3) else { continue }
      let stem = pt(x * 0.36, 0)
      let tip = pt(x, y)
      line([stem, tip], 11, 0x397144)
      let bud = stage.bud * b
      if !stage.mature && kind != .heart && kind != .snowdrop {
        let color: Int
        switch kind {
        case .crocus: color = 0x964bc3
        case .coneflower: color = 0x983758
        default: color = 0xe89c14
        }
        let round = kind == .marigold || kind == .coneflower
        petal(x, y, (round ? 26 : 16) * bud, (round ? 23 : 37) * bud, 0,
              stage.flush > 0 ? color : 0x85ac39)
        continue
      }
      switch kind {
      case .crocus:
        for j in -2...2 {
          petal(
            x, y, 26 * b, 44 * b, Double(j) * 0.38,
            [0x7840ad, 0xaa62df, 0xd6a2ff, 0xaa62df, 0x7840ad][j + 2])
        }
        line([pt(x, y - 24 * b), pt(x, y - 62 * b)], 8 * b, 0xffac32)
      case .snowdrop:
        let u = x + 46 * b
        if !stage.mature {
          line([tip, pt(x + 22 * b, y - 15 * b), pt(u, y)], 9, 0x498749)
          oval(u, y + 21 * bud, 15 * bud, 29 * bud, stage.flush > 0 ? 0x669285 : 0x669547)
          continue
        }
        line([tip, pt(x + 22 * b, y - 15 * b), pt(u, y + 4 * b)], 11 * b, 0x498749)
        for j in -1...1 {
          let angle = Double.pi + Double(j) * 0.52
          petal(u, y, 24 * b, 42 * b, angle, 0x497965)
          petal(u, y, 16 * b, 37 * b, angle, j == 0 ? 0xc4e4c2 : 0xfffef2)
        }
        oval(u, y, 10 * b, 12 * b, 0x629348)
      case .marigold:
        petal(x, y + 45 * b, 32 * b, 35 * b, 0.95, 0x478d45)
        flower(x, y, 54 * b, 5, 0xffc017, 0xe49816)
      case .coneflower:
        for j in -5...5 {
          petal(
            x, y, 10 * b, 35 * b, Double.pi + Double(j) * 0.29, j % 2 == 0 ? 0xc84986 : 0xf67db5)
        }
        oval(x, y, 32 * b, 24 * b, 0x8c4021)
        oval(x - 5 * b, y - 8 * b, 21 * b, 12 * b, 0xe88121)
      case .heart:
        let sign = x < 0 ? -1.0 : 1.0
        var prev = tip
        for j in 1...4 {
          let u = x + sign * Double(j) * 35 * b
          let v = y + Double(j * j - 4 * j) * 6 * b
          line([prev, pt(u, v)], 5 * b, 0x426639)
          prev = pt(u, v)
          if !stage.mature {
            oval(u, v + 11 * bud, 10 * bud, 15 * bud, stage.flush > 0 ? 0xcc3967 : 0x669547)
            continue
          }
          for s in [-1.0, 1] { petal(u, v + 53 * b, 16 * b, 25 * b, s * 0.48, 0xd73568) }
          oval(u, v + 55 * b, 7 * b, 12 * b, 0xfff3ea)
        }
      case .iris:
        for j in -1...1 {
          let angle = Double(j) * 0.86
          petal(x, y, 24 * b, 40 * b, angle, 0xffec65)
          petal(x, y, 23 * b, 35 * b, Double.pi + angle, 0xffb23d)
          petal(x, y, 5 * b, 14 * b, Double.pi + angle, 0xad5b26)
        }
      default: break
      }
    }
  }

  func shrub(_ kind: Species, _ p: Double, _ d: inout Dice) {
    let stage = Growth(p)
    let g = 0.35 + 0.65 * p
    for i in -6...6 {
      // Every cane has its own stream so adding buds never moves later stems.
      var cane = Dice(seed: d.next())
      guard abs(i) <= Int(6 * min(1, p * 1.6)) else { continue }
      let x = Double(i) * 32 + cane.jitter(14)
      let height = kind == .osier ? 340.0 : 273.0
      let y = -(height - abs(x) * 0.47 + cane.jitter(27)) * g
      let bend = kind == .butterfly ? x * 0.38 : x * 0.61
      let base = pt(x * 0.22, 0)
      let mid = pt(bend, y * 0.5)
      line([base, mid, pt(x, y)], kind == .osier ? 12 : 9, kind == .osier ? 0xab293a : 0x53573a)
      for j in 1...5 {
        let f = Double(j) / 6
        let u = f < 0.5 ? base.x + (bend - base.x) * f * 2 : bend + (x - bend) * (2 * f - 1)
        for sign in [-1.0, 1] {
          let angle = sign * 1.05 + cane.jitter(0.3)
          let color = cane.unit() < 0.5 ? 0x346940 : 0x669b4d
          if kind == .hydrangea {
            for delta in [-0.6, 0, 0.6] {
              petal(u, y * f, 16 * g, (delta == 0 ? 47 : 33) * g, angle + delta, color)
            }
          } else {
            petal(u, y * f, (kind == .osier ? 18 : 11) * g, 36 * g, angle, color)
          }
        }
      }
      guard stage.bud > 0 else { continue }
      if !stage.mature {
        let tint = kind == .butterfly ? 0x794ba2 : 0xd4d775
        petal(x, y, 13 * stage.bud, (kind == .osier ? 14 : 33) * stage.bud,
              x / 520, stage.flush > 0 ? tint : 0x8db947)
      } else if kind == .osier {
        guard i.isMultiple(of: 2) else { continue }
        for offset in [-23.0, 0, 23] {
          let v = y + cane.jitter(10)
          oval(x + offset, v, 22, 22, 0x6c4342)
          oval(x + offset, v, 16, 16, 0xfff8d9)
        }
      } else {
        for j in 0..<9 {
          let u = x + Double(j) * x * 0.019
          let v = y - Double(j) * 12
          let r = 14 - Double(j) * 1.25
          for _ in 0..<5 {
            let dx = cane.jitter(r * 2)
            let dy = cane.jitter(13)
            if kind == .butterfly {
              oval(u + dx, v + dy, r, r, cane.unit() < 0.5 ? 0x7040a4 : 0xc28cee)
            } else {
              oval(u + dx, v + dy, r * 2, r * 2, 0x98a361)
              flower(u + dx, v + dy, r * 1.8, 4, 0xfff7d9, 0xcac66e)
            }
          }
        }
      }
    }
  }
}
