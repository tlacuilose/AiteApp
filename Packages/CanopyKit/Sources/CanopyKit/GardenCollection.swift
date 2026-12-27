import Foundation

/// Reconciles live records with stable specimen assignments, including unplanted previews.
public struct GardenCollection: Sendable {
  public struct Entry: Sendable {
    public let id: UUID
    public let growth: Double
    public let planted: Bool
    public let form: GrowthForm?

    public init(id: UUID, growth: Double, planted: Bool, form: GrowthForm? = nil) {
      self.id = id
      self.growth = growth
      self.planted = planted
      self.form = form
    }

    public init(id: UUID, progress: Double, completed: Bool, durationInDays: Double) {
      self.init(
        id: id, growth: progress, planted: completed,
        form: GrowthForm(durationInDays: durationInDays))
    }

    fileprivate var key: UInt64 {
      id.uuidString.utf8.reduce(0) { ($0 &* 31) &+ UInt64($1) }
    }
  }

  private struct Assignment: Codable {
    let id: UInt64
    let species: Species
  }

  private struct State: Codable {
    var version = 3
    var seed: UInt64?
    var layout: GardenLayout?
    var history: DevelopmentHistory?
    var assignments: [Assignment] = []
    var order: [UInt64] = []
  }

  // Freeze the original mapping independently of future additions to Species.allCases.
  private static let original: [Species] = [
    .crocus, .snowdrop, .marigold, .coneflower, .heart, .iris, .butterfly, .hydrangea,
    .osier, .redbud, .dogwood, .willow, .oak, .magnolia, .alder,
  ]

  public let garden: Garden
  public func specimen(for id: UUID) -> Plant? { specimens[id] }
  private let specimens: [UUID: Plant]
  /// Persist this opaque value. Nil prevents overwriting an unreadable or newer snapshot.
  public let snapshot: Data?

  /// For upgrades pass the old JSON ID list as legacyOrder (empty Data if absent).
  /// Only the first import uses the original species mapping. New collections omit legacyOrder.
  public init(
    _ entries: [Entry], snapshot: Data? = nil, legacyOrder: Data? = nil, seed: UInt64? = nil
  ) {
    let decoder = JSONDecoder()
    let saved = snapshot.flatMap { try? decoder.decode(State.self, from: $0) }
    let supported = saved.flatMap { state -> State? in
      switch state.version {
      case 1: return state
      case 2: return state.history == nil ? nil : state
      case 3: return state.history != nil && state.seed != nil && state.layout != nil ? state : nil
      default: return nil
      }
    }
    var state = supported ?? State()
    // Empty first launch has no legacy landscape. A nonempty import retains the
    // original mapping even when the host has no saved order.
    let importing =
      supported == nil
      && (snapshot != nil
        || (legacyOrder != nil && (!entries.isEmpty || legacyOrder?.isEmpty == false)))
    let legacy = importing || state.version < 3
    let landscape: UInt64 =
      legacy ? 42 : state.seed ?? seed ?? entries.first?.key ?? UInt64.random(in: .min ... .max)
    let version: GardenLayout = legacy ? .legacy : state.layout ?? .regional
    if importing, let data = legacyOrder {
      state.order = (try? decoder.decode([UInt64].self, from: data)) ?? []
    }

    let records = entries.map { ($0.key, $0) }
    let current = Dictionary(records, uniquingKeysWith: { _, last in last })
    var assigned = Set<UInt64>()
    state.assignments = state.assignments.filter {
      current[$0.id] != nil && assigned.insert($0.id).inserted
    }
    // Reserve a place in the mix when a preview is created, even before it is planted.
    // Vary the automatic mix across collections without moving the original landscape.
    var nursery = Garden(seed: state.assignments.first?.id ?? records.first?.0 ?? 42)
    for item in state.assignments {
      nursery.appendUnique(Plant(id: item.id, species: item.species))
    }
    for (key, _) in records where assigned.insert(key).inserted {
      let species =
        importing
        ? Self.original[Int(key % UInt64(Self.original.count))]
        : nursery.plant().species
      state.assignments.append(Assignment(id: key, species: species))
    }

    var plants: [UUID: Plant] = [:]
    for item in state.assignments {
      guard let entry = current[item.id] else { continue }
      // Keep the saved habitat and identity even when a record changes size.
      let species = entry.form.map { item.species.variant(for: $0, id: item.id) } ?? item.species
      plants[entry.id] = Plant(id: item.id, species: species, growth: entry.growth)
    }
    var result = Garden(seed: landscape, layoutVersion: version)
    result.history = state.history ?? DevelopmentHistory()
    var included = Set<UInt64>()
    for key in state.order + records.map(\.0) {
      guard let entry = current[key], entry.planted, included.insert(key).inserted,
        let plant = plants[entry.id]
      else { continue }
      result.appendUnique(plant)
    }
    state.version = 3
    state.seed = landscape
    state.layout = version
    state.history = result.history
    state.order = result.plants.map(\.id)
    specimens = plants
    garden = result
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    self.snapshot = (snapshot == nil || supported != nil) ? try? encoder.encode(state) : nil
  }
}
