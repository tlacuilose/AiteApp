import Foundation

public enum Habitat: Int, CaseIterable, Codable, Sendable {
  case meadow, woodland, bank
  public var name: String { ["Sunny clearing", "Woodland glade", "Stream bank"][rawValue] }
  public var stages: [Int] {
    switch self {
    case .meadow: [1, 3, 5, 7, 9]
    case .woodland: [2, 3, 4, 6, 8]
    case .bank: [1, 2, 4, 7, 10]
    }
  }
  func stage(_ count: Int) -> Int { stages.filter { count >= $0 }.count }
  static func summary(_ plants: [Plant]) -> (Habitat, Int) {
    var votes = [0, 0, 0]
    var leader = Habitat.meadow
    var highest = 0
    for (index, plant) in plants.enumerated() {
      let h = plant.species.habitat
      votes[h.rawValue] += 1
      if votes[h.rawValue] > votes[leader.rawValue] { leader = h }
      highest = max(highest, leader.stage(index + 1))
    }
    return (leader, highest)
  }
}

public enum Species: Int, CaseIterable, Codable, Sendable {
  case crocus, snowdrop, marigold, coneflower, heart, iris, butterfly, hydrangea, osier,
    redbud, dogwood, willow, oak, magnolia, alder
  public var form: GrowthForm { GrowthForm(rawValue: rawValue / 3)! }
  public var habitat: Habitat { Habitat(rawValue: rawValue % 3)! }
  public var name: String {
    [
      "Woodland crocus", "Snowdrop", "Marsh marigold", "Purple coneflower", "Bleeding heart",
      "Yellow flag iris",
      "Butterfly bush", "Oakleaf hydrangea", "Red-osier dogwood", "Eastern redbud",
      "Flowering dogwood",
      "Goat willow", "White oak", "Southern magnolia", "Black alder",
    ][rawValue]
  }
  public var latin: String {
    [
      "Crocus tommasinianus", "Galanthus nivalis", "Caltha palustris", "Echinacea purpurea",
      "Lamprocapnos spectabilis", "Iris pseudacorus", "Buddleja davidii", "Hydrangea quercifolia",
      "Cornus sericea", "Cercis canadensis", "Cornus florida", "Salix caprea", "Quercus alba",
      "Magnolia grandiflora", "Alnus glutinosa",
    ][rawValue]
  }
}

public enum GrowthForm: Int, CaseIterable, Codable, Sendable {
  case groundcover, perennial, shrub, understory, canopy
}
public enum GardenFeature: String, CaseIterable, Sendable {
  case path, pond, stream, footbridge, waterLilies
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
  var size: Double { [0.32, 0.46, 0.61, 0.78, 1.0][tier] }
}

public struct Garden: Codable, Equatable, Sendable {
  public let seed: UInt64
  public private(set) var plants: [Plant] = []
  public init(seed: UInt64 = .random(in: .min ... .max)) { self.seed = seed }
  public var habitat: Habitat { Habitat.summary(plants).0 }
  public var features: [GardenFeature] {
    Array(GardenFeature.allCases.prefix(Habitat.summary(plants).1))
  }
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
      plants.append(specimen)
    }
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
        recent.filter { $0.species.form == form }.count < [3, 2, 2, 2, 1][form.rawValue]
      }
    return plant(choices[Int(rng.unit() * Double(choices.count))], growth: growth)
  }
  /// Favors the existing habitat and avoids immediate repetition when alternatives exist.
  @discardableResult public mutating func plant(_ form: GrowthForm, growth: Double = 1) -> Plant {
    var random = Dice(seed: seed &+ UInt64(plants.count))
    var id = random.next()
    while plants.contains(where: { $0.id == id }) { id = random.next() }
    let options = Species.allCases.filter { $0.form == form && $0 != plants.last?.species }
    let preferred = habitat
    let pool = options + (plants.isEmpty ? [] : options.filter { $0.habitat == preferred })
    let p = Plant(id: id, species: pool[Int(random.unit() * Double(pool.count))], growth: growth)
    plant(p)
    return p
  }
  public mutating func remove(id: UInt64) { plants.removeAll { $0.id == id } }
}
