import SwiftUI

public struct GardenView: View {
  /// Matching foreground for a host surface that continues below the garden.
  public static func foregroundColor(at date: Date) -> Color {
    let light = Light(date)
    let color = light.tint(0x477c54, 0x585d44, 0x534446, 0x192d39)
    return Color(
      red: Double(color >> 16) / 255, green: Double(color >> 8 & 255) / 255,
      blue: Double(color & 255) / 255)
  }

  let garden: Garden
  let plot: Int
  private let viewport: GardenViewport
  private let diagnostics: Bool
  /// Optional normalized area reserved for host content, in top-left coordinates.
  public init(_ garden: Garden, plot: Int = 0, avoiding overlay: CGRect? = nil) {
    self.init(garden, plot: plot, viewport: GardenViewport(exclusions: overlay.map { [$0] } ?? []))
  }
  public init(_ garden: Garden, plot: Int = 0, viewport: GardenViewport, diagnostics: Bool = false)
  {
    self.viewport = viewport
    self.diagnostics = diagnostics
    self.garden = garden
    self.plot = plot
  }
  var selected = true
  private var moment: GardenMoment?

  public func frozen(at moment: GardenMoment?) -> Self {
    var copy = self
    copy.moment = moment
    return copy
  }

  public var body: some View {
    GeometryReader { proxy in
      let plan = garden.scene(size: proxy.size, plot: plot, viewport: viewport)
      let site = plan.site
      MotionTimeline(site: site, selected: selected, moment: moment) { sample in
        let light = sample.light
        ZStack {
          Canvas { graphics, _ in
            graphics.withCGContext { Art(c: $0).sky(site, light, sample.time ?? 0) }
          }
          Terrain(plan: plan).equatable()
          if site.features.contains(.pond) {
            Canvas { graphics, _ in
              graphics.withCGContext { Art(c: $0).pondDetails(site, frame: sample) }
            }
          }
          ForEach(plan.layers) { layer in
            switch layer {
            case .structure(let prop):
              Canvas { graphics, _ in
                graphics.withCGContext { Art(c: $0).structure(prop) }
              }
            case .plant(let q):
              let pivot = sample.pivot(q)
              Canvas { graphics, _ in
                guard let plant = graphics.resolveSymbol(id: q.plant.id) else { return }
                if q.plant.tier >= 3 && sample.time != nil {
                  var base = graphics
                  let lower = Path(CGRect(x: 0, y: pivot, width: site.width, height: site.height))
                  let upper = Path(CGRect(x: 0, y: 0, width: site.width, height: pivot))
                  base.clip(to: lower, style: FillStyle(antialiased: false))
                  base.draw(plant, at: .zero, anchor: .topLeading)
                  graphics.clip(to: upper, style: FillStyle(antialiased: false))
                }
                graphics.concatenate(sample.transform(q))
                graphics.draw(plant, at: .zero, anchor: .topLeading)
              } symbols: {
                Specimen(q: q).equatable().frame(width: site.width, height: site.height).tag(
                  q.plant.id)
              }
              Canvas { graphics, _ in
                graphics.withCGContext { Art(c: $0).roots(q, in: plan) }
              }
            }
          }
          if !plan.visitors.isEmpty {
            Canvas { graphics, _ in
              graphics.withCGContext { Art(c: $0).wildlife(plan, frame: sample) }
            }
          }
        }
        .overlay {
          Canvas { graphics, _ in
            graphics.withCGContext {
              Art(c: $0).atmosphere(plan, sample)
              if diagnostics { plan.inspect(in: $0) }
            }
          }
        }
        .clipped()
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(site.habitat.name), \(garden.specimens(in:plot).count) plants"))
    }
  }
}

private struct Terrain: View, Equatable {
  let plan: ScenePlan
  var body: some View {
    Canvas { graphics, _ in
      graphics.withCGContext { Art(c: $0).ground(plan) }
    }
  }
}

// Resolve thousands of leaf and petal paths into one reusable image per
// planting. The animation only transforms the image, never the view frame.
private struct Specimen: View, Equatable {
  let q: Site.Placement
  @Environment(\.displayScale) private var displayScale

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.q == rhs.q }

  var body: some View {
    let bounds = q.drawingBounds
    if let image = q.raster(scale: min(3, displayScale)) {
      Image(decorative: image, scale: 1)
        .resizable()
        .frame(width: bounds.width, height: bounds.height)
        .position(x: bounds.midX, y: bounds.midY)
    } else {
      Canvas { graphics, _ in
        graphics.withCGContext { Art(c: $0).planting(q) }
      }
    }
  }
}

extension Site.Placement {
  var drawingBounds: CGRect {
    let margin = radius * 0.6 + 2
    let top = max(0, y - height * 1.2 - margin)
    let left = plant.tier >= 3 ? 0 : max(0, x - radius * 2.3)
    let right = plant.tier >= 3 ? frameWidth : min(frameWidth, x + radius * 2.3)
    return CGRect(x: left, y: top, width: right - left, height: y + margin - top).integral
  }

  func raster(scale: Double) -> CGImage? {
    let rect = drawingBounds
    guard rect.width > 0, rect.height > 0 else { return nil }
    let width = Int(ceil(rect.width * scale))
    let height = Int(ceil(rect.height * scale))
    guard
      let c = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    c.translateBy(x: 0, y: CGFloat(height))
    c.scaleBy(x: Double(width) / rect.width, y: -Double(height) / rect.height)
    c.translateBy(x: -rect.minX, y: -rect.minY)
    Art(c: c).planting(self)
    return c.makeImage()
  }
}

public struct PlantView: View {
  let plant: Plant
  public init(_ plant: Plant) { self.plant = plant }
  public var body: some View {
    Canvas { graphics, size in
      graphics.withCGContext { plant.draw(in: $0, size: size) }
    }.accessibilityLabel(Text("\(plant.species.name), \(Int(100*plant.growth)) percent grown"))
  }
}
extension Plant {
  /// Transparent specimen in a top-left origin context.
  public func draw(in c: CGContext, size: CGSize) {
    draw(in: c, size: size, shadow: true)
  }

  func draw(in c: CGContext, size: CGSize, shadow: Bool) {
    guard size.width > 0, size.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: CGRect(origin: .zero, size: size))
    Art(c: c).tree(
      self, size.width / 2, size.height * 0.92, growth,
      min(size.width / 620, size.height / 540) / self.size, shadow: shadow)
  }
}
extension Art {
  func ground(_ plan: ScenePlan) {
    terrain(plan)
    for q in plan.placements { bed(q, in: plan) }
  }
}

extension Garden {
  /// Draw a reproducible noon scene in a top-left coordinate system.
  public func draw(in c: CGContext, size: CGSize, plot: Int = 0, viewport: GardenViewport = .full) {
    scene(size: size, plot: plot, viewport: viewport).draw(in: c)
  }
}

extension ScenePlan {
  public func draw(in c: CGContext, diagnostics: Bool = false, moment: GardenMoment? = nil) {
    guard size.width > 0, size.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: CGRect(origin: .zero, size: size))
    let art = Art(c: c)
    let sample = MotionFrame(site, time: moment?.seconds, light: Light(hour: moment?.hour ?? 12))
    art.sky(site, sample.light, sample.time ?? 0)
    art.ground(self)
    art.pondDetails(site, frame: sample)
    for layer in layers {
      switch layer {
      case .plant(let q):
        c.saveGState()
        if q.plant.tier >= 3 && sample.time != nil {
          let pivot = sample.pivot(q)
          c.saveGState()
          c.clip(to: CGRect(x: 0, y: pivot, width: size.width, height: size.height))
          art.planting(q)
          c.restoreGState()
          c.clip(to: CGRect(x: 0, y: 0, width: size.width, height: pivot))
        }
        c.concatenate(sample.transform(q))
        art.planting(q)
        c.restoreGState()
        art.roots(q, in: self)
      case .structure(let prop): art.structure(prop)
      }
    }
    art.wildlife(self, frame: sample)
    art.atmosphere(self, sample)
    if diagnostics { inspect(in: c) }
  }

  func inspect(in c: CGContext) {
    c.saveGState()
    defer { c.restoreGState() }
    func outline(_ rect: CGRect, _ color: Int) {
      c.setFillColor(rgb(color, 0.09))
      c.fill(rect)
      c.setStrokeColor(rgb(color))
      c.stroke(rect, width: 1)
    }
    for rect in areas.quiet { outline(rect, 0x8291e3) }
    for rect in areas.exclusions { outline(rect, 0xac2053) }
    for q in placements {
      for rect in q.occupied { outline(rect, 0x00614e) }
      c.setFillColor(rgb(0xfffddd))
      c.fillEllipse(in: CGRect(x: q.x - 2, y: q.y - 2, width: 4, height: 4))
    }
    if let deckBounds { outline(deckBounds, 0xffb420) }
    for a in structures + visitors { outline(a.bounds, 0xffb420) }
    for rect in approaches { outline(rect, 0xffffda) }
    for a in lights { outline(a.bounds, 0xeafa6b) }
  }
}
