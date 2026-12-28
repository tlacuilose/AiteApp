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
    let ordered = placements.sorted { ($0.x, $0.plant.id) < ($1.x, $1.plant.id) }
    let entries = ordered.map { p in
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
      summary: narrative(text, ordered: ordered, light: date.map { Light($0) } ?? Light(hour: 12)),
      entries: entries)
  }

  private enum Position: String {
    case left = "Left"
    case center = "Center"
    case right = "Right"
  }
  private func horizontalPosition(_ x: Double) -> Position {
    x < size.width / 3 ? .left : x > size.width * 2 / 3 ? .right : .center
  }

  private func narrative(
    _ text: GuideLanguage, ordered: [Site.Placement], light: Light
  ) -> String {
    guard let first = ordered.first else {
      return text(
        "This plot is empty. Your first plant will appear here with a photo and notes about its species."
      )
    }

    // The article belongs to the localized name, not the surrounding sentence.
    func subject(_ placement: Site.Placement) -> String {
      text("the " + placement.plant.species.name.lowercased())
    }

    var lines: [String] = []
    if let next = ordered.last(where: { $0.plant.species != first.plant.species }) {
      lines.append(text("This plot has %lld plants.", ordered.count))
      // Tight layouts can put roots in the same fallback column.
      let cue =
        next.x - first.x > size.width * 0.05
        ? "Look for %@ and, farther to the right, %@."
        : "Look for %@ and %@."
      lines.append(text(cue, subject(first), subject(next)))
    } else if ordered.count > 1 {
      lines.append(
        text(
          "This plot has %lld plants of a single species, %@.", ordered.count,
          subject(first)))
    } else {
      let name = subject(first)
      switch horizontalPosition(first.x) {
      case .left: lines.append(text("Look for %@ on the left.", name))
      case .center: lines.append(text("Look for %@ near the center.", name))
      case .right: lines.append(text("Look for %@ on the right.", name))
      }
    }
    // Use realized accents only. A feature can be unlocked but rejected by the solver.
    let landmarks: [(GardenFeature, String)] = [
      (.glasshouse, "A glasshouse overlooks the meadow."),
      (.pavilion, "A pavilion stands in the glade."),
      (.arbor, "An arbor stands beside the path."),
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
      lines.append(text("Fireflies blink among the plants."))
    } else if light.night < 1, let visitor = visitors.first {
      switch visitor.kind {
      case .birds: lines.append(text("Watch for birds crossing the sky."))
      case .dragonflies: lines.append(text("Dragonflies skim the water."))
      case .butterflies: lines.append(text("Butterflies visit the flowers."))
      default: break
      }
    }
    return lines.joined(separator: " ")
  }
}
