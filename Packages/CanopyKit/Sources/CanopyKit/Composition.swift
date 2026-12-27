import CoreGraphics
import Foundation

extension Site.Placement {
  var occupied: [CGRect] {
    // Allow air below a high crown, but keep the trunk, wind and companion stems clear.
    let spread = plant.tier >= 3 ? crownRadius * 1.16 + height * 0.06 : radius * 2
    let crown = CGRect(
      x: crownX - spread, y: crownY - halfHeight * 1.18,
      width: spread * 2, height: halfHeight * 2.36)
    let root = CGRect(
      x: min(x, crownX) - radius * 0.66, y: min(crownY, y),
      width: abs(lean) + radius * 1.32, height: y - min(crownY, y) + radius * 0.32)
    return [crown, root]
  }
}

// Stable salts isolate feature families, even when a previous search exhausts its budget.
private enum Stream: UInt64 {
  case buildings = 510
  case butterflies = 931
  case birds = 937
  case dragonflies = 941
  case fireflies = 811
}

private struct Structure {
  let kind: GardenFeature
  let span, rise: Double
  init(_ kind: GardenFeature, _ span: Double, _ rise: Double) {
    self.kind = kind
    self.span = span
    self.rise = rise
  }
  static let primary = [
    Structure(.glasshouse, 89, 55), Structure(.pavilion, 73, 50),
    Structure(.arbor, 60, 47), Structure(.bench, 45, 22),
  ]
  static let light = Structure(.lanterns, 17, 27)
}

private struct Planner {
  typealias Accent = ScenePlan.Accent
  let site: Site
  let areas: GardenViewport
  let planting: [CGRect]
  let frame: CGRect
  let pond: CGRect
  var occupied: [CGRect] = []
  var decisions: [PlacementDecision] = []
  var structures: [Accent] = []
  var visitors: [Accent] = []
  var lights: [Accent] = []

  init(site: Site, areas: GardenViewport, placements: [Site.Placement]) {
    self.site = site
    self.areas = areas
    planting = placements.flatMap(\.occupied)
    frame = CGRect(x: 0, y: 0, width: site.width, height: site.height)
    pond =
      site.features.contains(.pond)
      ? site.pond(1.18).boundingBoxOfPath.insetBy(dx: -3 * site.unit, dy: -4 * site.unit) : .null
  }

  func rejection(_ rect: CGRect, allowPlant: Bool = false) -> PlacementRejection? {
    if !frame.contains(rect) { return .edge }
    if areas.exclusions.contains(where: { $0.intersects(rect) }) { return .overlay }
    if !allowPlant && planting.contains(where: { $0.intersects(rect) }) { return .planting }
    if occupied.contains(where: { $0.intersects(rect) }) { return .occupied }
    return nil
  }

  func obstacle(_ accent: Accent) -> PlacementRejection? {
    let rect = accent.bounds
    if let reason = rejection(rect) { return reason }
    if let approach = accent.approach, let reason = rejection(approach) { return reason }
    if rect.minY < site.ground(0.12) || rect.maxY > site.ground(0.87)
      || min(rect.minX, site.width - rect.maxX) < site.width * 0.028
    {
      return .edge
    }
    if pond.intersects(rect) || pond.intersects(accent.approach ?? .null) { return .surface }
    // The stem of the incoming channel is behind the pond. Only allow buildings
    // beyond its mouth, and keep the full facade outside the curve of the walk.
    if site.features.contains(.stream) && rect.minY < site.ground(site.pondCenter) {
      return .surface
    }
    for i in 0...12 {
      let t =
        ((rect.minY + rect.height * Double(i) / 12) / site.height - site.horizon)
        / (1 - site.horizon)
      if t >= site.walkStart
        && abs(site.walkCenter(t) - rect.midX) < rect.width / 2 + site.radius(t) + site.unit
      {
        return .surface
      }
    }
    return nil
  }

  // Score against permanent geometry. A new plant can invalidate an anchor,
  // but cannot reorder valid anchors. Smaller footprints are fallbacks.
  mutating func place(_ model: Structure, side: Double) -> Bool {
    var rejected: [PlacementRejection: Int] = [:]
    var best: Accent?
    var high = -Double.infinity
    let isLamp = model.kind == .lanterns
    for i in 0..<240 {
      let t = 0.37 + 0.46 * Double((i / 4) % 20) / 19
      guard t >= site.walkStart else { continue }
      let factor = [1.0, 0.83, 0.69][i / 80]
      let scale = site.unit * (0.55 + t * 0.58) * factor
      let sign = i.isMultiple(of: 2) ? side : -side
      let offset = i % 4 < 2 ? 5.0 : 16.0
      let path = site.walkCenter(t)
      let x = path + sign * (site.radius(t) + (model.span / 2 + offset) * scale)
      let y = site.ground(t)
      let bounds = CGRect(
        x: x - model.span * scale / 2, y: y - model.rise * scale,
        width: model.span * scale, height: (model.rise + 6) * scale)
      let doorstep = x - sign * 7 * scale
      let approach =
        isLamp || model.kind == .bench
        ? nil
        : CGRect(
          x: min(doorstep, path), y: y - scale, width: abs(doorstep - path), height: 5 * scale)
      let item = Accent(
        kind: model.kind, x: x, y: y, scale: scale, bounds: bounds, approach: approach)
      if let reason = obstacle(item) {
        rejected[reason, default: 0] += 1
        continue
      }
      let muted = areas.quiet.contains { $0.intersects(bounds) }
      let score =
        2 * factor - abs(t - (isLamp ? 0.79 : 0.66)) - offset / 120
        + (sign == side ? 0.06 : 0) - (muted ? 2 : 0)
      if score > high {
        best = item
        high = score
      }
    }
    decisions.append(.init(feature: model.kind, bounds: best?.bounds, rejected: rejected))
    guard let best else { return false }
    structures.append(best)
    occupied.append(best.bounds.insetBy(dx: -3 * site.unit, dy: -3 * site.unit))
    if let approach = best.approach { occupied.append(approach) }
    return true
  }

  mutating func flight(_ kind: GardenFeature, stream: Stream) {
    var dice = Dice(seed: site.seed &+ stream.rawValue)
    var rejected: [PlacementRejection: Int] = [:]
    var best: Accent?
    var high = -Double.infinity
    for i in 0..<72 {
      let x: Double
      let y: Double
      switch kind {
      case .dragonflies:
        // Vary both axes. The foreground band stays close to the near bank
        // even when the host obscures the middle of a legacy pond.
        let near = i >= 24
        let edge = site.center * 2 - site.trail(site.deckLanding) / site.width
        x =
          site.width
          * (near
            ? edge + dice.jitter(site.water * 0.85) : site.center + dice.jitter(site.water * 0.76))
        y = site.ground(
          near
            ? site.deckLanding + dice.jitter(0.105) + 0.035
            : site.pondCenter + dice.jitter(site.pondDepth * 0.7))
      case .birds:
        x = site.width * (0.13 + dice.unit() * 0.57)
        y = site.height * (0.16 + dice.unit() * 0.12)
      default:
        x = site.width * (0.5 + dice.jitter(0.43))
        y = site.ground(0.42 + dice.unit() * 0.36)
      }
      let u = site.unit * (i % 3 == 2 ? 0.78 : 1)
      let box = CGRect(x: x - 22 * u, y: y - 11 * u, width: 44 * u, height: 22 * u)
      if let reason = rejection(box) {
        rejected[reason, default: 0] += 1
        continue
      }
      let focus = kind == .dragonflies ? site.ground(site.pondCenter) : site.height * 0.72
      let cost =
        abs(y - focus) / site.height + (areas.quiet.contains { $0.intersects(box) } ? 1 : 0)
      let score = u / site.unit - cost
      if score > high {
        high = score
        best = Accent(kind: kind, x: x, y: y, scale: u, bounds: box)
      }
    }
    // Reserve the whole swept silhouette before planning the next family.
    if kind == .birds, let anchor = best {
      let u = anchor.scale
      search: for width in [100.0, 70.0] {
        let limit = Int((width - 44) / 4)
        for step in 0...limit {
          for direction in [-1.0, 1] {
            let x = anchor.x + direction * Double(step) * 2 * u
            let route = CGRect(
              x: x - width * u / 2, y: anchor.y - 11 * u, width: width * u, height: 22 * u)
            guard rejection(route) == nil, !areas.quiet.contains(where: { $0.intersects(route) })
            else { continue }
            best = Accent(kind: kind, x: x, y: anchor.y, scale: u, bounds: route)
            break search
          }
        }
      }
    }
    if kind == .butterflies && site.features.contains(.wildflowers) {
      let path = site.walk
      let u = site.unit
      site.borderGeometry(bed: { _, _, _ in }) { _, tip, z, _ in
        guard z >= 0.65 * u, !path.contains(tip) else { return }
        let x = tip.x + 11 * u
        let y = tip.y - 6 * u
        let route = CGRect(x: x - 22 * u, y: y - 11 * u, width: 44 * u, height: 22 * u)
        guard rejection(route) == nil, !areas.quiet.contains(where: { $0.intersects(route) }) else {
          return
        }
        let score = 2 - abs(y / site.height - 0.74)
        if score > high {
          high = score
          best = Accent(kind: kind, x: x, y: y, scale: u, bounds: route, landing: tip)
        }
      }
    }
    decisions.append(.init(feature: kind, bounds: best?.bounds, rejected: rejected))
    if let best {
      visitors.append(best)
      occupied.append(best.bounds)
    }
  }

  mutating func fireflies() {
    var dice = Dice(seed: site.seed &+ Stream.fireflies.rawValue)
    let u = site.unit
    // 1.55 s pulses, staggered by 0.4 s within 2.6 s slots. No simultaneous
    // neighbors and at most three illuminated actors, including at wraparound.
    var counts = Array(repeating: 0, count: 5)
    for ordinal in 0..<88 {
      let x = site.width * (0.5 + dice.jitter(0.46))
      let y = site.ground(0.02 + dice.unit() * 0.78)
      let bounds = CGRect(x: x - 16 * u, y: y - 12 * u, width: 32 * u, height: 24 * u)
      guard rejection(bounds, allowPlant: true) == nil else { continue }
      let first = ordinal % 5
      for offset in 0..<5 {
        let slot = (first + offset) % 5
        guard counts[slot] < 3,
          !lights.contains(where: {
            Int(($0.delay + 0.01) / 2.6) == slot && $0.bounds.intersects(bounds)
          })
        else { continue }
        let delay = 2.6 * Double(slot) + 0.4 * Double(counts[slot])
        lights.append(
          Accent(
            kind: .fireflies, x: x, y: y, scale: u, bounds: bounds, ordinal: ordinal, delay: delay))
        counts[slot] += 1
        break
      }
      if lights.count == 15 { break }
    }
  }
}

extension Site {
  func plan(_ placements: [Placement], avoiding overlay: CGRect = .null) -> ScenePlan {
    plan(placements, areas: GardenViewport(exclusions: overlay.isNull ? [] : [overlay]))
  }

  func plan(_ placements: [Placement], areas: GardenViewport) -> ScenePlan {
    var terrain = self
    var deck: PlacementDecision?
    if features.contains(.viewingDeck) {
      let blocked = areas.exclusions.contains { $0.intersects(deckBounds) }
      if blocked { terrain.features.remove(.viewingDeck) }
      deck = PlacementDecision(
        feature: .viewingDeck, bounds: blocked ? nil : deckBounds,
        rejected: blocked ? [.overlay: 1] : [:])
    }
    var solver = Planner(site: terrain, areas: areas, placements: placements)
    if let deck {
      solver.decisions.append(deck)
      if let bounds = deck.bounds { solver.occupied.append(bounds) }
    }
    if width > 0 && height > 0 {
      var dice = Dice(seed: seed &+ Stream.buildings.rawValue)
      let side = dice.unit() < 0.5 ? -1.0 : 1.0
      for model in Structure.primary where features.contains(model.kind) {
        if solver.place(model, side: side) { break }
      }
      if features.contains(.lanterns) { _ = solver.place(.light, side: -side) }
      if features.contains(.birds) { solver.flight(.birds, stream: .birds) }
      if features.contains(.butterflies) { solver.flight(.butterflies, stream: .butterflies) }
      if features.contains(.dragonflies) { solver.flight(.dragonflies, stream: .dragonflies) }
      if features.contains(.fireflies) { solver.fireflies() }
    }
    let layers =
      placements.map(ScenePlan.Upright.plant) + solver.structures.map(ScenePlan.Upright.structure)
    return ScenePlan(
      site: terrain, placements: placements, structures: solver.structures,
      visitors: solver.visitors, lights: solver.lights,
      layers: layers.sorted(by: ScenePlan.Upright.behind),
      areas: areas, decisions: solver.decisions)
  }
}

extension Site {
  /// Reserve a modest path-side site before placing roots. Never let a changing
  /// host overlay or an unlocked tier move an established specimen.
  var futureCourtyard: CGRect {
    guard layoutVersion == .regional, !reservesWater else { return .null }
    var finished = self
    finished.features = [.path, habitat == .meadow ? .glasshouse : .pavilion]
    let area = GardenViewport.centered.pixels(CGSize(width: width, height: height))
    let plan = finished.plan([], areas: area)
    guard let anchor = plan.structures.first else { return .null }
    return anchor.bounds.union(anchor.approach ?? .null)
  }
}
