import Foundation

public enum Habitat: Int, CaseIterable, Codable, Sendable {
  case meadow, woodland, bank
  public var name: String { ["Sunny clearing", "Woodland glade", "Stream bank"][rawValue] }
  static func dominant(_ plants: [Plant]) -> Habitat {
    var votes = Array(repeating: 0, count: allCases.count)
    var leader = Habitat.meadow
    for plant in plants {
      let h = plant.species.habitat
      votes[h.rawValue] += 1
      if votes[h.rawValue] > votes[leader.rawValue] { leader = h }
    }
    return leader
  }
}

public enum GrowthForm: Int, CaseIterable, Codable, Sendable {
  case groundcover, perennial, shrub, understory, canopy
}
public struct Plant: Identifiable, Codable, Equatable, Sendable {
  public let id: UInt64
  public let species: Species
  public var growth: Double {
    get { fraction.isFinite ? clamp(fraction) : 0 }
    set { fraction = newValue.isFinite ? clamp(newValue) : 0 }
  }
  private var fraction: Double = 0
  public init(id: UInt64 = .random(in: .min ... .max), species: Species, growth: Double = 1) {
    self.id = id
    self.species = species
    self.growth = growth
  }
  var tier: Int { species.form.rawValue }
  var size: Double { species.form.traits.size }
}

public enum GardenLayout: Int, Codable, Sendable {
  case legacy = 1
  case regional = 2
}

public struct Garden: Codable, Equatable, Sendable {
  public let seed: UInt64
  public let layoutVersion: GardenLayout
  public private(set) var plants: [Plant] = []
  public init(seed: UInt64 = .random(in: .min ... .max), layoutVersion: GardenLayout = .regional) {
    self.seed = seed
    self.layoutVersion = layoutVersion
  }
  // Old Codable gardens have no history. Reconstruct once from their planting order.
  var history = DevelopmentHistory()
  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    seed = try values.decode(UInt64.self, forKey: .seed)
    layoutVersion = try values.decodeIfPresent(GardenLayout.self, forKey: .layoutVersion) ?? .legacy
    history =
      try values.decodeIfPresent(DevelopmentHistory.self, forKey: .history) ?? DevelopmentHistory()
    for plant in try values.decode([Plant].self, forKey: .plants) { self.plant(plant) }
  }

  public var developmentPoints: Int { plants.developmentPoints }
  public var tier: GardenTier {
    let points = developmentPoints
    return GardenTier.allCases.last { $0.rawValue <= points } ?? .clearing
  }
  public func district(in plot: Int) -> GardenDistrict {
    GardenDistrict(
      habitat: history.habitat(in: plot), points: specimens(in: plot).developmentPoints, tier: tier)
  }
  public var habitat: Habitat { district(in: 0).habitat }
  public var features: [GardenFeature] { district(in: 0).features }
  public var plotCount: Int { max(1, (plants.count + 9) / 10) }
  public func specimens(in plot: Int) -> [Plant] {
    guard (0..<plotCount).contains(plot) else { return [] }
    return Array(plants.dropFirst(plot * 10).prefix(10))
  }
  /// Inserts a specimen or updates the existing specimen with that identity.
  public mutating func plant(_ specimen: Plant) {
    if let i = plants.firstIndex(where: { $0.id == specimen.id }) {
      plants[i] = specimen
    } else {
      appendUnique(specimen)
    }
  }
  // Call only after reconciliation or an identity lookup has proved uniqueness.
  mutating func appendUnique(_ specimen: Plant) {
    history.record(specimen, plot: plants.count / 10)
    plants.append(specimen)
  }
  /// Choose an underrepresented layer in this plot, favoring an initial tree or shrub.
  @discardableResult public mutating func plant(growth: Double = 1) -> Plant {
    let n = plants.count % 10
    let recent = plants.suffix(n)
    let forms = GrowthForm.allCases
    var rng = Dice(seed: seed &+ UInt64(plants.count) &+ 703)
    let choices =
      n == 0
      ? [.canopy, .understory, .shrub]
      : forms.filter { form in
        recent.filter { $0.species.form == form }.count < form.traits.quota
      }
    return plant(choices[Int(rng.unit() * Double(choices.count))], growth: growth)
  }
  /// Favors the existing habitat and avoids immediate repetition when alternatives exist.
  @discardableResult public mutating func plant(_ form: GrowthForm, growth: Double = 1) -> Plant {
    var random = Dice(seed: seed &+ UInt64(plants.count))
    var id = random.next()
    while plants.contains(where: { $0.id == id }) { id = random.next() }
    let options = Species.allCases.filter { $0.form == form && $0 != plants.last?.species }
    let preferred = Habitat.dominant(plants)
    let pool = options + (plants.isEmpty ? [] : options.filter { $0.habitat == preferred })
    let p = Plant(id: id, species: pool[Int(random.unit() * Double(pool.count))], growth: growth)
    plant(p)
    return p
  }
  public mutating func remove(id: UInt64) { plants.removeAll { $0.id == id } }
}

private extension Array where Element == Plant {
  var developmentPoints: Int { reduce(0) { $0 + $1.species.form.contribution } }
}
