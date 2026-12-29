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

/// Only founding habitats persist. Decoding older histories ignores their obsolete awards.
struct DevelopmentHistory: Codable, Equatable, Sendable {
  private var habitats: [Habitat] = []

  // Older v3 readers require this key and rebuild missing awards from live plants.
  private enum OutputKeys: CodingKey { case habitats, awards }

  func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: OutputKeys.self)
    try values.encode(habitats, forKey: .habitats)
    try values.encode([String: Int](), forKey: .awards)
  }

  mutating func record(_ plant: Plant, plot: Int) {
    guard plot == habitats.count else { return }
    var habitat = plant.species.habitat
    if habitat == habitats.last {
      habitat = Habitat.allCases[(habitat.rawValue + 1) % Habitat.allCases.count]
    }
    habitats.append(habitat)
  }

  func habitat(in plot: Int) -> Habitat {
    habitats.indices.contains(plot) ? habitats[plot] : .meadow
  }
}
