import CoreGraphics
import Foundation

// A planting is one collection entry. Companions share its growth and do
// not vote on habitat, advance features or consume additional plot slots.
struct Planting {
  enum SitePreference { case path, shade, water, open, lawn }
  let preference: SitePreference
  let depth: Double
  let count: Int

  init(_ preference: SitePreference, _ depth: Double, _ count: Int = 1) {
    self.preference = preference
    self.depth = depth
    self.count = count
  }
}

extension Species {
  var planting: Planting {
    switch self {
    case .crocus: return Planting(.path, 0.82, 5)
    case .snowdrop: return Planting(.shade, 0.70, 5)
    case .marigold: return Planting(.water, 0.37, 3)
    case .coneflower: return Planting(.path, 0.69, 3)
    case .heart: return Planting(.shade, 0.60, 3)
    case .iris: return Planting(.water, 0.32, 3)
    case .butterfly: return Planting(.open, 0.55, 3)
    case .hydrangea: return Planting(.shade, 0.52, 5)
    case .osier: return Planting(.water, 0.33, 5)
    case .redbud: return Planting(.open, 0.38)
    case .dogwood: return Planting(.shade, 0.34)
    case .willow: return Planting(.water, 0.28)
    case .oak: return Planting(.lawn, 0.26)
    case .magnolia: return Planting(.lawn, 0.30)
    case .alder: return Planting(.water, 0.19)
    }
  }
}

extension Species {
  // Representative mature heights in metres. These are garden-sized
  // selections within the species range, not record or optimal heights.
  var matureMetres: ClosedRange<Double> {
    switch self {
    case .crocus: return 0.10...0.15
    case .snowdrop: return 0.12...0.24
    case .marigold: return 0.30...0.55
    case .coneflower: return 0.9...1.2
    case .heart: return 0.6...0.9
    case .iris: return 0.7...1.0
    case .butterfly: return 1.9...3.5
    case .hydrangea: return 1.3...2.4
    case .osier: return 1.6...2.7
    case .redbud: return 6.1...9.1
    case .dogwood: return 4.6...7.6
    case .willow: return 7...10
    case .oak: return 21...29
    case .magnolia: return 18.5...24
    case .alder: return 15.5...18.2
    }
  }

  // Typical full-growth drawing height in local art units before zoom.
  var drawingHeight: Double {
    switch self {
    case .oak: return 625
    case .magnolia: return 640
    case .alder: return 660
    case .willow: return 340
    case .redbud: return 390
    case .dogwood: return 370
    case .crocus, .iris: return 410
    case .snowdrop, .heart, .coneflower: return 360
    default: return 390
    }
  }
}

extension Plant {
  var matureHeight: Double {
    var dice = Dice(seed: id &+ 0x7183)
    let range = species.matureMetres
    return range.lowerBound + dice.unit() * (range.upperBound - range.lowerBound)
  }

  // Compress the physical scale to keep flowers visible at phone resolution.
  // No input from plot density or available crown width.
  func projectedHeight(in site: Site) -> Double {
    let ratio = matureHeight / 18
    let scale = min(site.width * 0.57, site.height * 0.50)
    return scale * max(0.055, pow(ratio, ratio < 1 ? 0.78 : 0.48))
  }
}

extension Site.Placement {
  struct Member {
    let plant: Plant
    let x, y, zoom: Double
  }

  var members: [Member] {
    let count = plant.species.planting.count
    if count == 1 { return [Member(plant: plant, x: x, y: y, zoom: zoom)] }
    var dice = Dice(seed: plant.id &+ 391)
    let shrub = plant.tier == 2
    let lean = slope + dice.jitter(0.07)
    let span = shrub ? 0.91 : 0.77
    var group = [Member(plant: plant, x: x, y: y, zoom: zoom * (shrub ? 0.84 : 0.75))]
    for i in 1..<count {
      let side = i.isMultiple(of: 2) ? 1.0 : -1.0
      let front = i > 2
      let dx = side * ((front ? 0.38 : span) + dice.jitter(0.07))
      let dy = (front ? 0.16 : lean * dx - 0.02) + dice.jitter(0.04)
      let size = (front ? 0.39 : 0.56) + dice.jitter(0.08)
      let neighbor = Plant(id: dice.next(), species: plant.species, growth: plant.growth)
      group.append(
        Member(plant: neighbor, x: x + dx * radius, y: y + dy * radius, zoom: zoom * size))
    }
    return group.sorted { $0.y < $1.y }
  }
}

extension Art {
  func planting(_ q: Site.Placement) {
    let haze = 0.26 * clamp(1 - q.depth)
    c.saveGState()
    defer { c.restoreGState() }
    c.beginTransparencyLayer(auxiliaryInfo: nil)
    for m in q.members {
      let leader = q.plant.tier == 2 ? 0.84 : q.plant.tier < 2 ? 0.75 : 1
      let rise = q.height / (q.zoom * q.plant.size * q.plant.species.drawingHeight * leader)
      tree(
        m.plant, m.x, m.y, m.plant.growth, m.zoom, gardenRise: rise,
        reach: q.crownRadius / q.radius,
        lean: q.lean / (q.height * 0.67), frameWidth: q.frameWidth, sightline: q.sightline)
    }
    c.setBlendMode(.sourceAtop)
    c.setFillColor(rgb(0x9ecdc4, haze))
    c.fill(c.boundingBoxOfClipPath)
    c.endTransparencyLayer()
  }

  // A scalloped underplanting gives each mass one continuous footprint.
  func bed(_ q: Site.Placement, in site: Site) {
    guard q.plant.tier < 3 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    site.clipToSoil(c)
    let r = q.radius * (0.6 + 0.4 * q.plant.growth)
    var d = Dice(seed: q.plant.id &+ 817)
    let shrub = q.plant.tier == 2
    let shade = q.plant.species.planting.preference == .shade
    for i in -3...3 {
      let dx = r * Double(i) * 0.32
      oval(
        q.x + dx, q.y + dx * q.slope, r * 0.49, r * (0.24 + d.jitter(0.05)),
        shade ? 0x30553a : 0x52683d, shrub ? 0.23 : 0.1)
    }
    for _ in 0..<48 {
      let a = d.unit() * 2 * Double.pi
      let x = q.x + cos(a) * r * (1.08 + d.jitter(0.12))
      let y = q.y + (x - q.x) * q.slope + sin(a) * r * (0.22 + d.jitter(0.05))
      oval(
        x, y, r * (0.14 + d.unit() * 0.17), r * 0.078,
        d.unit() < 0.45 ? 0x47683c : 0x81994c, shrub ? 0.54 : 0.27)
    }
  }
}
