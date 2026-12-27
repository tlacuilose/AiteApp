import CoreGraphics
import Foundation

struct Site: Equatable {
  let width: Double, height: Double, seed: UInt64, habitat: Habitat
  var features: Set<GardenFeature>
  var layoutVersion: GardenLayout = .legacy
  var tier: GardenTier = .clearing
  var reservesWater: Bool {
    layoutVersion == .legacy || habitat == .bank || features.contains(.pond)
  }
  var aspect: Double { width / height }
  var horizon: Double { aspect < 0.7 ? 0.32 : aspect < 1.25 ? 0.41 : 0.48 }
  var phase: Double { Double((seed &* 11_400_714_819_323_198_485) >> 32) / 683_565_276 }
  var center: Double { 0.5 + 0.085 * sin(phase) }
  // Keep the pond legible in a panorama and the arch shallow on tall screens.
  var bankScale: Double { min(1, 1.65 / aspect) }
  var water: Double { (habitat == .bank ? 0.21 : 0.155) * bankScale }
  // Leave visible stream between the rear bank and hedge on short canvases.
  var pondCenter: Double {
    // A lower foreground basin keeps the landing away from the central skyline.
    if layoutVersion == .regional && habitat == .bank { return 0.55 }
    return 0.245 + max(0, pondDepth - 0.123) * 1.7
  }
  var pondDepth: Double { min(0.15, max(0.04, 0.084 * width * bankScale / (height - ground(0)))) }
  func ground(_ t: Double) -> Double { (horizon + (1 - horizon) * t) * height }
  func trail(_ t: Double, bankWidth: Double? = nil) -> Double {
    let turn = sin(phase) > 0 ? -1.0 : 1.0
    let blend = clamp((t - deckLanding) / (max(0.82, deckLanding + 0.26) - deckLanding))
    let bend = clamp((deckLanding - t) / deckLanding)
    let distantTurn = 0.045 * sin(phase + 7 * t) * bend * bend
    return
      (center + distantTurn + turn * (bankWidth ?? water) * 0.9 * (1 - blend) + 0.105
      * sin(5 * t + phase) * t
      * blend)
      * width
  }
  func radius(_ t: Double) -> Double {
    width * bankScale * (0.004 + 0.009 * clamp(t / 0.32) + 0.074 * t * t)
  }

  struct Placement: Equatable {
    let plant: Plant, x: Double, y: Double, zoom: Double, radius: Double, height: Double
    var slope: Double = 0
    var lean: Double = 0
    var depth: Double = 0
    var frameWidth: Double = 0
    var sightline: CGRect = .zero
    var crownX: Double { x + lean }
    var crownRadius: Double {
      switch plant.species {
      case .oak: return height * 0.24 + radius * 0.18
      case .magnolia: return height * 0.18 + radius * 0.24
      case .alder: return height * 0.16 + radius * 0.24
      case .willow, .dogwood, .redbud: return max(radius, height * 0.41)
      default: return radius
      }
    }
    // Compare projected foliage, leaving the open space below tree crowns usable.
    var crownY: Double { y - height * (plant.tier >= 3 ? 0.67 : 0.46) }
    var halfHeight: Double { height * (plant.tier >= 3 ? 0.34 : 0.55) }
    var mass: Double { crownRadius * halfHeight }
  }

  private func bedEdge(at t: Double, radius r: Double, left: Bool, tier: Int, rise: Double)
    -> Double
  {
    let maxBank = 0.21 * bankScale
    let pondX = center * width
    let a = trail(t, bankWidth: 0.155 * bankScale)
    let b = trail(t, bankWidth: maxBank)
    let roots = (tier < 3 ? 1.15 : 0.76) * r
    let clear = radius(t) + roots
    var edge = left ? min(a, b) - clear : max(a, b) + clear
    if !reservesWater {
      let gap = clear + (tier < 3 ? 0.5 * r : 0)
      return trail(t) + (left ? -gap : gap)
    }
    // Reserve the largest reachable water surfaces before planting. The sinuous channel
    // stays within 0.073 widths of center at every depth.
    let reach = (tier < 3 ? 0.37 : 0.12) * r / (height - ground(0))
    if t <= pondCenter + reach {
      let channel = 0.073 * width + roots
      edge = left ? min(edge, pondX - channel) : max(edge, pondX + channel)
    }
    let depth = max(0, abs(t - pondCenter) - reach) / pondDepth
    if depth < 1.215 {
      let bed = maxBank * width * sqrt(1.215 * 1.215 - depth * depth) + roots
      edge = left ? min(edge, pondX - bed) : max(edge, pondX + bed)
    }
    // A hard corridor protects the central span even when all ten
    // specimens are trees. Only the outer edges may be overhung.
    if ground(t) >= ground(pondCenter - pondDepth)
      && ground(t) - max(rise * 1.1, 2.1 * r) <= ground(deckLanding)
    {
      let aboveDeck = tier == 4 && ground(t) - max(2.1 * r, rise * 0.22) > ground(deckLanding)
      let protected =
        aboveDeck ? 0.60 * maxBank * width + 0.36 * r : 0.58 * maxBank * width + 1.12 * r
      edge = left ? min(edge, pondX - protected) : max(edge, pondX + protected)
    }
    if tier < 3 && ground(t) >= ground(deckLanding) - 0.35 * r
      && ground(t) - rise * 1.12 <= ground(deckLanding)
    {
      let landing = maxBank * width * 0.9 + 1.45 * r
      edge = left ? min(edge, pondX - landing) : max(edge, pondX + landing)
    }
    return edge
  }

  // Reserve mature space. Fit changes lateral spread, never the mature height.
  func layout(_ plants: [Plant]) -> [Placement] {
    guard width > 0, height > 0 else { return [] }
    let courtyard = futureCourtyard
    var result: [Placement] = []
    let unit = min(height / 560, width / 660)
    let maxBank = 0.21 * bankScale
    let pondX = center * width
    let sightline: CGRect =
      !reservesWater
      ? .zero
      : CGRect(
        x: pondX - width * maxBank * 0.72, y: ground(pondCenter),
        width: width * maxBank * 1.44, height: ground(deckLanding) - ground(pondCenter))
    var balance = 0.0
    var total = 0.0
    for plant in plants {
      var rng = Dice(seed: seed ^ plant.id)
      var best: Placement?
      var highest = -Double.infinity
      let tree = plant.tier >= 3
      let planting = plant.species.planting
      let target = planting.depth + rng.jitter(0.07)
      // Half widths in the same local coordinates as Art.tree, including wind.
      let spread = plant.species.profile.spread
      let naturalHeight = plant.projectedHeight(in: self)
      let fits = [1.0, 0.89, 0.76, 0.65, 0.80, 0.56]
      for i in 0..<(48 * fits.count) {
        let t = 0.08 + (plant.tier == 4 ? 0.86 : 0.82) * rng.unit()
        let y = ground(t)
        let fit = fits[i / 48]
        let rise = naturalHeight * (0.93 + 0.22 * t)
        let canopy = plant.tier == 4
        let zoom =
          canopy
          ? rise * (0.087 + 0.068 * fit) / 222
          : min(
            unit * (0.5 + 0.22 * t) * (tree ? 0.88 : 0.93),
            rise / (plant.size * (tree ? 325 : 235))) * fit
        let r = zoom * plant.size * 222
        if y - rise * 1.025 < height * 0.045 { continue }
        let margin =
          canopy ? 1.42 * r : max(r * (tree ? 1 : 1.79), zoom * plant.size * spread) + width * 0.012
        let left = i.isMultiple(of: 2)
        let edge = bedEdge(at: t, radius: r, left: left, tier: plant.tier, rise: rise)
        let gap = (left ? edge : width - edge) - margin
        if gap < 0 { continue }
        let inset = margin + gap * rng.unit()
        let x = left ? inset : width - inset
        var q = Placement(plant: plant, x: x, y: y, zoom: zoom, radius: r, height: rise)
        q.depth = t
        q.frameWidth = width
        q.sightline = sightline
        if canopy {
          // Trunks root in a narrow strip. Crowns can reach into the sky
          // above a path or water, independently of their root position.
          let room = min(width * 0.45, q.crownRadius)
          let proposed = x + rng.jitter(rise * 0.074)
          q.lean = max(-rise * 0.085, min(rise * 0.085, max(room, min(width - room, proposed)) - x))
          let low = clamp((y - ground(pondCenter - pondDepth) - rise * 0.31) / (rise * 0.19))
          let boundary = maxBank * width * 0.57 + low * q.crownRadius * 0.68
          if reservesWater && abs(q.crownX - pondX) < boundary {
            q.lean = pondX + (left ? -boundary : boundary) - x
            if abs(q.lean) > rise * 0.09 { continue }
          }
        }
        var score = -abs(target - t) * 2.1 - (1 - fit) * (canopy ? 0.5 : tree ? 4.2 + t * 2 : 3.4)
        if !courtyard.isNull && q.occupied.contains(where: { $0.intersects(courtyard) }) {
          score -= 2.8
        }
        // Keep a sightline through the center of the pond and across the deck.
        if reservesWater && y >= ground(pondCenter - pondDepth)
          && q.crownY - q.halfHeight < ground(deckLanding)
        {
          let above = canopy && y - 0.42 * rise > ground(pondCenter)
          let intrusion = above ? 0 : (maxBank * width * 0.8 + r - abs(x - pondX)) / r
          score -= max(0, intrusion) * 6
        }
        let pathGap = abs(x - trail(t, bankWidth: reservesWater ? maxBank : water)) - radius(t)
        switch planting.preference {
        case .water where !reservesWater:
          score -= abs(pathGap - 1.45 * r) / width * 3
        case .water:
          score -= abs(abs(x - pondX) - width * maxBank - r) / width * 3
        case .path:
          score -= abs(pathGap - 1.45 * r) / width * 3
        case .shade:
          score += abs(x / width - 0.5) * 0.8
          if result.contains(where: { $0.plant.tier >= 3 && $0.y < y && abs($0.x - x) < $0.radius })
          {
            score += 0.48
          }
        case .lawn:
          score += min(pathGap / width, 0.27) * 1.3
        case .open:
          score -= abs(pathGap - 2 * r) / width
        }
        let side = x < width / 2 ? -1.0 : 1.0
        score -= side * balance / (total + q.mass) * 1.4

        for other in result {
          if (other.x < width / 2) == (x < width / 2) { score -= canopy ? 1.2 : 0.58 }
          let dx = abs(other.x - x)
          let separation = hypot(
            abs(q.crownX - other.crownX) / (q.crownRadius + other.crownRadius),
            (other.crownY - q.crownY) / (other.halfHeight + q.halfHeight))
          let grove = canopy && other.plant.tier == 4
          score -= max(0, (grove ? 0.78 : 1.02) - separation) * 7
          score -= max(0, (grove ? 0.45 : 0.7) - separation) * 14
          let roots = hypot(dx, (other.y - y) * 1.6) / (other.radius + r)
          score -= max(0, 0.59 - roots) * 8
          if tree && other.plant.tier >= 3 {
            // A shared canopy is plausible, but two bases must stay distinct.
            let spacing = hypot(dx, (other.y - y) * 1.2) / (other.radius + r)
            score -= max(0, 0.54 - spacing) * 92
          }
          // Check the visible stem separately from the crown. A new tall
          // tree in front of a bed should frame it rather than split it.
          let near = q.y > other.y ? q : other
          let far = q.y > other.y ? other : q
          if near.plant.tier == 4 && far.plant.tier == 3 {
            let cover = hypot(
              (near.crownX - far.crownX) / near.crownRadius,
              (near.crownY - far.crownY) / near.halfHeight)
            score -= max(0, 1.08 - cover) * 24
          }
          if near.plant.tier >= 3 {
            let stemTop = near.crownY + near.halfHeight * 0.65
            let overlap = clamp((far.y - stemTop) / far.halfHeight)
            let stemX = near.x + near.lean * clamp((near.y - far.crownY) / (near.height * 0.67))
            let crossing = abs(stemX - far.crownX) / far.crownRadius
            score -= max(0, 1.15 - crossing) * overlap * (grove ? 0.75 : 10)
            if far.plant.tier < 3 {
              score -= max(0, 0.65 - crossing) * overlap * 14
            }
          } else if far.plant.tier < 3 {
            score -= max(0, 0.46 - dx / (r + other.radius)) * 1.6
          }
          if tree || other.plant.tier >= 3 {
            // Avoid visually joining the rear trunk to the nearer crown.
            if far.plant.tier >= 3 {
              let vertical = abs(near.crownY - (far.y - 0.3 * far.radius))
              let overlap = clamp(1.4 - vertical / (near.halfHeight + 0.3 * far.radius))
              score -= max(0, 1 - dx / near.radius) * (3 * overlap + 0.7)
            }
            if tree && other.plant.tier >= 3 {
              let spacing = dx / (r + other.radius)
              let stemGap = abs(q.x + 0.43 * q.lean - other.x - 0.43 * other.lean)
              score -= max(0, 0.24 - stemGap / (r + other.radius)) * 15
              score -= max(0, 0.55 - spacing) * 3.5
              score -= max(0, 0.29 - spacing) * 21
            }
          }
          if plant.tier == 2 && other.plant.tier == 2 {
            let distance = hypot(dx, (other.y - y) * 1.95) / (other.radius + r)
            score -= max(0, 1.72 - distance) * 20
          } else if other.plant.species == plant.species {
            score -= abs(separation - 1) * 0.12
          }
        }
        if score > highest {
          if !tree {
            let bend =
              (trail(t + 0.05, bankWidth: maxBank) - trail(t - 0.05, bankWidth: maxBank)) / width
            let bank = (x < pondX ? 1.0 : -1.0) * (t < pondCenter ? -1 : 1)
            q.slope = planting.preference == .water ? bank * 0.23 : max(-0.26, min(0.26, bend * 6))
          }
          best = q
          highest = score
        }
      }
      if let q = best {
        result.append(q)
        balance += (q.x < width / 2 ? -1 : 1) * q.mass
        total += q.mass
      } else {
        // The outside foreground is always clear of water and the trail.
        let x = balance > 0 ? width * 0.13 : width * 0.87
        let zoom = unit * 0.22
        result.append(
          Placement(
            plant: plant, x: x, y: ground(0.78), zoom: zoom,
            radius: zoom * plant.size * 222, height: naturalHeight * (0.93 + 0.22 * 0.78),
            depth: 0.78, frameWidth: width, sightline: sightline))
      }
    }
    return result.sorted { ($0.y, $0.plant.id) < ($1.y, $1.plant.id) }
  }
}

// The same footprints define the visible surfaces and their clipping masks.
extension Site {
  // The near edge of the viewing deck shares the trail endpoint.
  var deckLanding: Double { pondCenter + pondDepth * (0.69 + 0.43) }
  // Project a timber walk from the trail into sheltered water. The direction
  // follows the approach on either bank. Depth zero is the shoreline landing.
  func deckPoint(_ fraction: Double, _ side: Double) -> P {
    let x = trail(deckLanding)
    let y = ground(deckLanding)
    let end = center * width + (x - center * width) * 0.24
    let farY = ground(pondCenter + pondDepth * 0.10)
    let radius = max(radius(deckLanding), width * water * 0.135)
    return pt(
      x + (end - x) * fraction + side * radius * (1 - 0.24 * fraction),
      y + (farY - y) * fraction)
  }

  var walkStart: Double {
    features.contains(.viewingDeck) ? deckLanding : features.contains(.pond) ? pondCenter : 0
  }
  private func outline(_ point: (Double, Double) -> P) -> CGPath {
    let path = CGMutablePath()
    for i in 0...90 {
      let p = point(Double(i) / 90, -1)
      if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    for i in (0...90).reversed() { path.addLine(to: point(Double(i) / 90, 1)) }
    path.closeSubpath()
    return path
  }

  func walkCenter(_ t: Double) -> Double {
    // Tuck the end under even the narrowest part of the irregular bank.
    let inset =
      features.contains(.pond) && !features.contains(.viewingDeck)
      ? 0.2 * clamp((deckLanding - t) / (deckLanding - pondCenter)) : 0
    return trail(t) * (1 - inset) + center * width * inset
  }

  var walk: CGPath {
    outline { f, sign in
      let t = walkStart + f * (1 - walkStart)
      return pt(walkCenter(t) + sign * radius(t), ground(t))
    }
  }

  var stream: CGPath {
    outline { t, sign in
      let offset = 0.064 * sin(5 * t + phase) * (1 - t)
      return pt(width * (center + offset + sign * (0.009 + t * 0.025)), ground(t * pondCenter))
    }
  }

  func shore(angle a: Double, scale: Double = 1) -> P {
    let r = scale + 0.08 * sin(3 * a + phase) + 0.045 * cos(7 * a)
    return pt(width * (center + water * r * cos(a)), ground(pondCenter + pondDepth * r * sin(a)))
  }

  func pond(_ scale: Double = 1) -> CGPath {
    let path = CGMutablePath()
    for i in 0..<90 {
      let a = Double(i) / 90 * Double.pi * 2
      let p = shore(angle: a, scale: scale)
      if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
  }

  func clipToSoil(_ c: CGContext, approaches: [CGRect] = []) {
    let bounds = CGRect(x: 0, y: ground(0), width: width, height: height - ground(0))
    func exclude(_ surface: CGPath) {
      c.addRect(bounds)
      c.addPath(surface)
      c.clip(using: .evenOdd)
    }
    for rect in approaches { exclude(CGPath(rect: rect, transform: nil)) }
    if features.contains(.path) { exclude(walk) }
    if features.contains(.pond) { exclude(pond(1.09)) }
    if features.contains(.stream) { exclude(stream) }
  }
}
