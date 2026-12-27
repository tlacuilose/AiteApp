import CoreGraphics
import Foundation

/// Rectangles are fractions of the host frame, measured from its upper left.
/// Hard exclusions protect text from accents. Quiet regions influence ranking only.
public struct GardenViewport: Equatable, Sendable {
  public let exclusions: [CGRect]
  public let quiet: [CGRect]
  public init(exclusions: [CGRect] = [], quiet: [CGRect] = []) {
    self.exclusions = exclusions
    self.quiet = quiet
  }

  public static let full = GardenViewport()
  public static let centered = GardenViewport(exclusions: [
    CGRect(x: 0.12, y: 0.32, width: 0.76, height: 0.35)
  ])

  func pixels(_ size: CGSize) -> GardenViewport {
    func resolve(_ rect: CGRect) -> CGRect? {
      guard !rect.isEmpty, !rect.isInfinite else { return nil }
      let clipped = rect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
      guard !clipped.isEmpty else { return nil }
      return clipped.applying(CGAffineTransform(scaleX: size.width, y: size.height))
    }
    return GardenViewport(
      exclusions: exclusions.compactMap(resolve), quiet: quiet.compactMap(resolve))
  }
}

public enum PlacementRejection: String, CaseIterable, Sendable {
  case edge, overlay, planting, surface, occupied
}

public struct PlacementDecision: Equatable, Sendable {
  public let feature: GardenFeature
  public let bounds: CGRect?
  public let rejected: [PlacementRejection: Int]
  public var placed: Bool { bounds != nil }
}

/// One immutable solution per plot, viewport and frame. Art consumes it without re-solving.
public struct ScenePlan: Equatable {
  struct Accent: Equatable {
    let kind: GardenFeature
    let x, y, scale: Double
    let bounds: CGRect
    var approach: CGRect? = nil
    var ordinal = 0
    var delay = 0.0
    var landing: CGPoint? = nil
  }

  enum Upright: Equatable, Identifiable {
    enum Key: Hashable { case plant(UInt64), feature(GardenFeature) }
    case plant(Site.Placement)
    case structure(Accent)
    var id: Key {
      switch self {
      case .plant(let q): .plant(q.plant.id)
      case .structure(let a): .feature(a.kind)
      }
    }
    var depth: Double {
      switch self {
      case .plant(let q): q.y
      case .structure(let a): a.y
      }
    }
    private var tie: String {
      switch self {
      case .plant(let q): "p" + String(q.plant.id)
      case .structure(let a): "s" + a.kind.rawValue
      }
    }
    static func behind(_ a: Self, _ b: Self) -> Bool {
      a.depth == b.depth ? a.tie < b.tie : a.depth < b.depth
    }
  }

  let site: Site
  let placements: [Site.Placement]
  let structures: [Accent]
  let visitors: [Accent]
  let lights: [Accent]
  let layers: [Upright]
  let areas: GardenViewport
  public let decisions: [PlacementDecision]
  public var size: CGSize { CGSize(width: site.width, height: site.height) }
  public var habitat: Habitat { site.habitat }
  public var deckBounds: CGRect? { site.features.contains(.viewingDeck) ? site.deckBounds : nil }
  var approaches: [CGRect] { structures.compactMap(\.approach) }
  public var plantCount: Int { placements.count }
}

extension Garden {
  func site(_ size: CGSize, _ plot: Int) -> Site {
    let district = district(in: plot)
    return Site(
      width: size.width, height: size.height,
      seed: seed &+ UInt64(clamping: plot) &* 701,
      habitat: district.habitat, features: Set(district.features), layoutVersion: layoutVersion,
      tier: tier)
  }

  public func scene(size: CGSize, plot: Int = 0, viewport: GardenViewport = .full) -> ScenePlan {
    let frame =
      size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0
      ? size : .zero
    let site = site(frame, plot)
    let plants = site.layout(specimens(in: plot))
    return site.plan(plants, areas: viewport.pixels(frame))
  }
}

extension Site {
  var unit: Double { min(width, height) / 400 }
  var deckBounds: CGRect {
    let ends = [deckPoint(0, -1), deckPoint(0, 1), deckPoint(1, -1), deckPoint(1, 1)]
    let deck = ends.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
    return deck.insetBy(dx: -2 * unit, dy: -7 * unit).offsetBy(dx: 0, dy: -4 * unit)
  }
}

extension Garden {
  /// Preview another landscape while preserving every specimen, award and district.
  public func reseeded(_ seed: UInt64) -> Garden {
    var copy = Garden(seed: seed, layoutVersion: layoutVersion)
    copy.history = history
    for plant in plants { copy.appendUnique(plant) }
    return copy
  }
}
