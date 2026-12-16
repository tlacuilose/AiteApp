import CoreGraphics
import Foundation

struct Site {
  let width: Double, height: Double, seed: UInt64, habitat: Habitat
  let stage: Int
  var aspect: Double { width / height }
  var horizon: Double { aspect < 0.7 ? 0.32 : aspect < 1.25 ? 0.41 : 0.48 }
  var phase: Double { Double((seed &* 11400714819323198485) >> 32) / 683565276 }
  var center: Double { 0.5 + 0.085 * sin(phase) }
  var water: Double { habitat == .bank ? 0.21 : 0.155 }
  func ground(_ t: Double) -> Double { (horizon + (1 - horizon) * t) * height }
  func trail(_ t: Double) -> Double {
    let turn = sin(phase) > 0 ? -1.0 : 1.0
    let blend = clamp((t - 0.37) / 0.45)
    return (center + turn * water * 0.9 * (1 - blend) + 0.105 * sin(5 * t + phase) * t * blend)
      * width
  }
  func radius(_ t: Double) -> Double { width * (0.013 + 0.074 * t * t) }

  struct Placement {
    let plant: Plant, x: Double, y: Double, zoom: Double, radius: Double
  }
  // Reserve mature space even for a sprout. Seed each specimen separately.
  func layout(_ plants: [Plant]) -> [Placement] {
    var result: [Placement] = []
    let unit = min(height / 560, width / 660)
    for plant in plants.sorted(by: { $0.tier > $1.tier }) {
      var rng = Dice(seed: seed ^ plant.id)
      var best: Placement?
      var highest = -Double.infinity
      let riparian = plant.species.habitat == .bank
      let target = riparian ? 0.31 : [0.83, 0.72, 0.54, 0.35, 0.21][plant.tier]
      for _ in 0..<96 {
        let t = 0.06 + 0.87 * rng.unit()
        let y = ground(t)
        let zoom = unit * (0.49 + 0.24 * t)
        let r = zoom * plant.size * 222
        let left = rng.unit() < 0.5
        let inner = max(radius(t) + 0.64 * r, t < 0.41 ? water * width + 0.26 * r : 0)
        let bank = t < 0.41 ? width * center : trail(t)
        let gap = (left ? bank : width - bank) - inner - r
        if gap < 0 { continue }
        let x = bank + (left ? -1 : 1) * (inner + gap * rng.unit())
        if t < 0.41 && abs(x - trail(t)) < radius(t) + 0.35 * r { continue }
        let candidate = Placement(plant: plant, x: x, y: y, zoom: zoom, radius: r)
        var score = -abs(target - t) * 2.2
        if y - r * 1.5 < ground(0.39) && abs(x - width * center) < water * width * 0.91 + r * 0.52
          && t > 0.26
        {
          score -= 4.5
        }
        if riparian { score -= abs(abs(x / width - center) - water) * 3 }
        if plant.species.habitat == .woodland { score += abs(x / width - 0.5) * 0.6 }
        for other in result {
          let separation =
            hypot(other.x - x, (other.y - other.radius * 0.72 - y + r * 0.72) * 1.18)
            / (other.radius + r)
          score -= max(0, 0.86 - separation) * 5
          if other.plant.species == plant.species { score -= abs(separation - 1) * 0.17 }
        }
        if score > highest {
          best = candidate
          highest = score
        }
      }
      // A very narrow bed may reject every candidate. Retain the specimen at a smaller scale.
      result.append(
        best
          ?? Placement(
            plant: plant, x: width * 0.15, y: ground(target), zoom: unit * 0.32,
            radius: unit * 0.32 * plant.size * 222))
    }
    return result.sorted { $0.y < $1.y }
  }
}
