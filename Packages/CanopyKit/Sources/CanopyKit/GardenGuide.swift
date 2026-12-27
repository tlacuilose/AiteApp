import Foundation

// The standalone scene audit is compiled directly with swiftc.
var guideBundle: Bundle {
  #if SWIFT_PACKAGE
    .module
  #else
    .main
  #endif
}

struct GuideLanguage {
  let bundle: Bundle
  init(_ locale: Locale) {
    let language = locale.language.languageCode?.identifier == "es" ? "es" : "en"
    bundle =
      guideBundle.url(forResource: language, withExtension: "lproj")
      .flatMap(Bundle.init(url:)) ?? guideBundle
  }

  func callAsFunction(_ key: String, _ args: CVarArg...) -> String {
    let format = bundle.localizedString(forKey: key, value: key, table: "Guide")
    return args.isEmpty ? format : String(format: format, arguments: args)
  }
}

public struct GardenGuide: Equatable, Sendable {
  public struct Entry: Identifiable, Equatable, Sendable {
    public let plant: Plant
    public var id: UInt64 { plant.id }
    public let name, description, form, position: String
    public var latin: String { plant.species.latin }
    public var matureHeightInMetres: ClosedRange<Double> { plant.species.matureMetres }
    public var photograph: SpeciesPhotograph { plant.species.notes.photograph }
  }

  public let tier, habitat, summary: String
  public let entries: [Entry]
}

extension ScenePlan {
  /// Ordered by root position so readers can walk the plot from left to right.
  /// Omit the date for a static noon scene. Live views pass their local display time.
  public func guide(locale: Locale = .current, at date: Date? = nil) -> GardenGuide {
    let text = GuideLanguage(locale)
    let entries = placements.sorted { ($0.x, $0.plant.id) < ($1.x, $1.plant.id) }.map { p in
      let species = p.plant.species
      let position = horizontalPosition(p.x).rawValue
      let form: String
      switch species.form {
      case .groundcover: form = "Ground cover"
      case .perennial: form = "Perennial"
      case .shrub: form = "Shrub"
      case .understory: form = "Understory tree"
      case .canopy: form = "Canopy tree"
      }
      return GardenGuide.Entry(
        plant: p.plant, name: text(species.name),
        description: text(species.notes.description), form: text(form), position: text(position))
    }
    return GardenGuide(
      tier: text(site.tier.name), habitat: text(habitat.name),
      summary: narrative(text, light: date.map { Light($0) } ?? Light(hour: 12)), entries: entries)
  }

  private enum Position: String {
    case left = "Left"
    case center = "Center"
    case right = "Right"
  }
  private func horizontalPosition(_ x: Double) -> Position {
    x < size.width / 3 ? .left : x > size.width * 2 / 3 ? .right : .center
  }

  private func narrative(_ text: GuideLanguage, light: Light) -> String {
    guard let focal = placements.max(by: { $0.height < $1.height }) else {
      return text("There are no plants in this clearing yet.") + " "
        + text(
          "Your first planting will appear here, along with a photograph and notes about its species."
        )
    }
    let name = text(focal.plant.species.name)
    var lines: [String] = []
    if plantCount > 1 {
      switch habitat {
      case .meadow: lines.append(text("This meadow has %lld plantings.", plantCount))
      case .woodland: lines.append(text("The woodland shelters %lld plantings.", plantCount))
      case .bank:
        lines.append(text("On the bank, %lld plantings share the damp ground.", plantCount))
      }
    }
    switch horizontalPosition(focal.x) {
    case .left: lines.append(text("%@ grows on the left.", name))
    case .center: lines.append(text("%@ grows near the center.", name))
    case .right: lines.append(text("%@ grows on the right.", name))
    }
    // Use realized accents only. A feature can be unlocked but rejected by the solver.
    let landmarks: [(GardenFeature, String)] = [
      (.glasshouse, "A glasshouse overlooks the meadow."),
      (.pavilion, "A pavilion stands in the glade."),
      (.arbor, "An arbor frames a turn along the walk."),
      (.bench, "A bench offers a place to pause beside the path."),
      (.viewingDeck, "A viewing deck reaches out over the pond."),
      (.stream, "A stream feeds the pond."), (.pond, "A pond fills a hollow in the bank."),
      (.stonePath, "A stone path leads through the garden."),
      (.path, "A path winds through the plantings."),
      (.ferns, "Ferns spread across the woodland floor."),
      (.wildflowers, "Wildflowers dot the grass."),
    ]
    let terrain = site.features.subtracting([.glasshouse, .pavilion, .arbor, .bench])
    let visible = terrain.union(structures.map(\.kind))
    if let landmark = landmarks.first(where: { visible.contains($0.0) }) {
      lines.append(text(landmark.1))
    }
    if light.night > 0.5 && !lights.isEmpty {
      lines.append(text("Fireflies glow among the plants."))
    } else if light.night < 1, let visitor = visitors.first {
      switch visitor.kind {
      case .birds: lines.append(text("Birds fly above the garden."))
      case .dragonflies: lines.append(text("Dragonflies skim the water."))
      case .butterflies: lines.append(text("Butterflies visit the flowers."))
      default: break
      }
    }
    return lines.joined(separator: " ")
  }
}
