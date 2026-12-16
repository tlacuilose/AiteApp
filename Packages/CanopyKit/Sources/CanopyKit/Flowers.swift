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
    let growth = 0.22 + 0.78 * p
    let open = clamp((p - 0.36) / 0.64)
    for i in -8...8 {
      let a = Double(i) * 0.105 + d.jitter(0.065)
      let h = (kind == .iris ? 267.0 : 172.0) + d.jitter(55)
      let x = Double(i) * 10
      fill(
        [pt(x - 15, 0), pt(x + sin(a) * h * growth, -cos(a) * h * growth), pt(x + 14, 0)],
        i % 2 == 0 ? 0x35734b : 0x74a846)
    }
    for i in -2...2 {
      let x = Double(i) * 86 + d.jitter(14)
      let y = -(338 - abs(x) * 0.56 + d.jitter(28)) * growth
      let stem = pt(x * 0.36, 0)
      let tip = pt(x, y)
      let b = open * (1 + d.jitter(0.09))
      line([stem, tip], 9, 0x397144)
      if b <= 0 { continue }
      switch kind {
      case .crocus:
        for j in -2...2 {
          petal(
            x, y, 23 * b, 42 * b, Double(j) * 0.38,
            [0x7840ad, 0xaa62df, 0xd6a2ff, 0xaa62df, 0x7840ad][j + 2])
        }
        line([pt(x, y - 24 * b), pt(x, y - 62 * b)], 8 * b, 0xffac32)
      case .snowdrop:
        let u = x + 44 * b
        line([tip, pt(x + 22 * b, y - 15 * b), pt(u, y + 4 * b)], 7 * b, 0x498749)
        for j in -1...1 {
          petal(u, y, 14 * b, 34 * b, Double.pi + Double(j) * 0.48, j == 0 ? 0xd0e6cd : 0xfffef2)
        }
        oval(u, y, 10 * b, 12 * b, 0x629348)
      case .marigold:
        petal(x, y + 45 * b, 32 * b, 35 * b, 0.95, 0x478d45)
        flower(x, y, 51 * b, 5, 0xffcc17, 0xe49816)
      case .coneflower:
        for j in -5...5 {
          petal(
            x, y, 10 * b, 35 * b, Double.pi + Double(j) * 0.29, j % 2 == 0 ? 0xc84986 : 0xf67db5)
        }
        oval(x, y, 28 * b, 20 * b, 0x8c4021)
        oval(x - 5 * b, y - 8 * b, 21 * b, 12 * b, 0xe88121)
      case .heart:
        let sign = x < 0 ? -1.0 : 1.0
        var prev = tip
        for j in 1...4 {
          let u = x + sign * Double(j) * 35 * b
          let v = y + Double(j * j - 4 * j) * 6 * b
          line([prev, pt(u, v)], 5 * b, 0x426639)
          prev = pt(u, v)
          for s in [-1.0, 1] { petal(u, v + 42 * b, 12 * b, 19 * b, s * 0.48, 0xd73568) }
          oval(u, v + 45 * b, 5 * b, 10 * b, 0xfff3ea)
        }
      case .iris:
        for j in -1...1 {
          let angle = Double(j) * 0.86
          petal(x, y, 21 * b, 38 * b, angle, 0xffec65)
          petal(x, y, 19 * b, 31 * b, Double.pi + angle, 0xffb23d)
          petal(x, y, 5 * b, 14 * b, Double.pi + angle, 0xad5b26)
        }
      default: break
      }
    }
  }

  func shrub(_ kind: Species, _ p: Double, _ d: inout Dice) {
    let g = 0.24 + 0.76 * p
    let b = clamp((p - 0.46) * 2)
    for i in -6...6 {
      let x = Double(i) * 32 + d.jitter(14)
      let y = -(273 - abs(x) * 0.47 + d.jitter(27)) * g
      line([pt(x * 0.22, 0), pt(x, y)], 8, 0x53573a)
      for j in 0..<9 {
        let f = Double(j + 1) / 10
        for s in [-1.0, 1] {
          petal(
            x * (0.22 + 0.78 * f), y * f, kind == .butterfly ? 10 : 24, 39 * g,
            s * 1.05 + d.jitter(0.3), d.unit() < 0.5 ? 0x346940 : 0x669b4d)
        }
      }
      if kind == .osier { continue }
      for j in 0..<9 {
        let u = x + Double(j) * x * 0.019 * b
        let v = y - Double(j) * 12 * b
        let r = (12 - Double(j)) * b
        for _ in 0..<5 {
          let dx = d.jitter(r * 2)
          let dy = d.jitter(13) * b
          if kind == .butterfly {
            oval(u + dx, v + dy, r, r, d.unit() < 0.5 ? 0x8050b1 : 0xc28cee)
          } else {
            flower(u + dx, v + dy, r * 1.8, 4, 0xfff7d9, 0xcac66e)
          }
        }
      }
    }
    if kind == .osier {
      for i in -5...5 {
        let x = Double(i) * 36
        let y = -(344 - abs(x) * 0.47 + d.jitter(27)) * g
        line([pt(x * 0.28, 0), pt(x, y)], 7, 0xa12e37)
        for j in 1...6 {
          let t = Double(j) / 6
          let u = x * (0.28 + 0.72 * t)
          petal(u, y * t, 16 * g, 26 * g, j % 2 == 0 ? -1.1 : 1.1, 0x86b957)
        }
        for _ in 0..<12 { oval(x + d.jitter(23) * b, y + d.jitter(14) * b, 6 * b, 6 * b, 0xfff8d9) }
      }
    }
  }
}
