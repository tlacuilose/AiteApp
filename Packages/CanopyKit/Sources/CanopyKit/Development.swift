import Foundation

extension GrowthForm {
  public init(durationInDays days: Double) {
    switch days.isFinite ? days : 0 {
    case ..<4: self = .groundcover
    case ..<14: self = .perennial
    case ..<60: self = .shrub
    case ..<180: self = .understory
    default: self = .canopy
    }
  }

  public var contribution: Int { traits.contribution }
}

public enum GardenTier: Int, CaseIterable, Sendable {
  case clearing = 0
  case garden = 3
  case cultivated = 10
  case botanical = 25
  case established = 50
  case grand = 100
  case reserve = 200

  public var name: String {
    switch self {
    case .clearing: "Wild clearing"
    case .garden: "Garden"
    case .cultivated: "Cultivated garden"
    case .botanical: "Botanical garden"
    case .established: "Established botanical garden"
    case .grand: "Grand botanical garden"
    case .reserve: "Botanical reserve"
    }
  }
}

public enum GardenFeature: String, CaseIterable, Sendable {
  case path, pond, stream, viewingDeck, waterLilies
  case wildflowers, ferns, butterflies, birds, dragonflies, fish, fireflies
  case bench, arbor, pavilion, glasshouse, stonePath, lanterns, cascade, sanctuary
}

/// A district keeps its founding habitat. Later plots specialize independently.
public struct GardenDistrict: Equatable, Sendable {
  public let habitat: Habitat
  public let points: Int
  public let tier: GardenTier

  public var features: [GardenFeature] {
    var result: [GardenFeature] = []
    // Once established, even a district of ten small flowers can mature with
    // the wider garden. New districts still begin with their own first planting.
    let local: Int
    switch tier {
    case .grand, .reserve: local = points >= 10 ? max(points, 28) : points
    case .established: local = points >= 10 ? max(points, 18) : points
    default: local = points
    }
    func add(_ threshold: Int, _ features: GardenFeature...) {
      if local >= threshold { result += features }
    }
    switch habitat {
    case .meadow:
      add(3, .path, .wildflowers)
      add(5, .butterflies)
      add(10, .bench)
      add(18, .arbor)
      add(28, .birds)
    case .woodland:
      add(3, .ferns)
      add(5, .path)
      add(8, .birds)
      add(12, .bench)
      add(18, .butterflies)
      add(28, .pavilion)
    case .bank:
      add(3, .pond)
      add(5, .path, .dragonflies)
      add(8, .stream)
      add(12, .viewingDeck)
      add(18, .waterLilies, .fish)
      add(28, .cascade)
    }
    if tier.rawValue >= GardenTier.cultivated.rawValue && points >= 3 { result.append(.fireflies) }
    if tier.rawValue >= GardenTier.botanical.rawValue && result.contains(.path) {
      result.append(.stonePath)
    }
    if tier.rawValue >= GardenTier.established.rawValue && result.contains(.path) {
      result.append(.lanterns)
    }
    if tier.rawValue >= GardenTier.grand.rawValue && habitat == .meadow && local >= 18 {
      result.append(.glasshouse)
    }
    if tier == .reserve && points >= 10 { result.append(.sanctuary) }
    return result
  }
}

/// Freeze contributions on first planting. Deleted records leave only an ID and its award.
struct DevelopmentHistory: Codable, Equatable, Sendable {
  private struct Award: Codable, Equatable, Sendable {
    let plot: Int
    let points: Int
  }
  private var awards: [String: Award] = [:]
  private var habitats: [Habitat] = []

  func contains(_ id: UInt64) -> Bool { awards[String(id)] != nil }

  mutating func record(_ plant: Plant, plot: Int) {
    if plot == habitats.count {
      var habitat = plant.species.habitat
      if habitat == habitats.last {
        habitat = Habitat.allCases[(habitat.rawValue + 1) % Habitat.allCases.count]
      }
      habitats.append(habitat)
    }
    guard !contains(plant.id) else { return }
    awards[String(plant.id)] = Award(plot: plot, points: plant.species.form.contribution)
  }

  var points: Int { awards.values.reduce(0) { $0 + $1.points } }
  func district(_ plot: Int, tier: GardenTier) -> GardenDistrict {
    let points = awards.values.reduce(0) { $0 + ($1.plot == plot ? $1.points : 0) }
    return GardenDistrict(
      habitat: habitats.indices.contains(plot) ? habitats[plot] : .meadow,
      points: points, tier: tier)
  }
}
