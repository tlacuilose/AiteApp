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
  public init(_ garden: Garden, plot: Int = 0) {
    self.garden = garden
    self.plot = plot
  }
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var phase

  public var body: some View {
    GeometryReader { proxy in
      let site = garden.site(proxy.size, plot)
      let placements = site.layout(garden.specimens(in: plot))
      let moving = !reduceMotion && phase == .active
      TimelineView(.animation(minimumInterval: moving ? 1.0 / 15 : 60, paused: phase != .active)) {
        frame in
        let light = Light(frame.date)
        let time = moving ? frame.date.timeIntervalSinceReferenceDate : 0
        ZStack {
          Canvas { graphics, _ in
            graphics.withCGContext { Art(c: $0).sky(site, light, time) }
          }
          Terrain(site: site).equatable()
          if site.stage >= 2 {
            Canvas { graphics, _ in
              graphics.withCGContext { Art(c: $0).pondDetails(site, time: time) }
            }
          }
          ForEach(placements, id: \.plant.id) { q in
            if q.plant.tier < 3 {
              Canvas { graphics, _ in
                graphics.withCGContext { Art(c: $0).bed(q, in: site) }
              }
            }
            let bend = moving ? q.wind(time) : 0
            Canvas { graphics, _ in
              guard let plant = graphics.resolveSymbol(id: q.plant.id) else { return }
              // Shear inside the drawing, keeping the layout and accessibility bounds fixed.
              graphics.concatenate(
                CGAffineTransform(a: 1, b: 0, c: bend, d: 1, tx: -bend * q.y, ty: 0))
              graphics.draw(plant, at: .zero, anchor: .topLeading)
            } symbols: {
              Specimen(q: q).equatable().frame(width: site.width, height: site.height).tag(
                q.plant.id)
            }
            Canvas { graphics, _ in
              graphics.withCGContext { Art(c: $0).roots(q, in: site) }
            }
          }
        }
        .overlay {
          let shade = Color(red: 0.045, green: 0.075, blue: 0.23).opacity(
            light.night * light.night * 0.69)
          LinearGradient(
            stops: [
              .init(color: .clear, location: site.horizon * 0.45),
              .init(color: shade, location: site.horizon * 0.84),
              .init(color: shade, location: 1),
            ], startPoint: .top, endPoint: .bottom)
          Color.orange.opacity(light.warmth * 0.12)
          Canvas { graphics, _ in
            graphics.withCGContext { Art(c: $0).fireflies(site, light, time) }
          }
        }
        .clipped()
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text("\(garden.habitat.name), \(garden.specimens(in:plot).count) plants"))
    }
  }
}

extension Site.Placement {
  func wind(_ time: Double) -> Double {
    let gust = sin(time * 1.45 - x * 0.009) + 0.4 * sin(time * 2.4 - x * 0.017)
    let flutter = sin(time * 3.6 + Double(plant.id % 100))
    return (gust + flutter * 0.28) * (plant.tier < 2 ? 0.047 : 0.018)
  }
}

private struct Terrain: View, Equatable {
  let site: Site
  var body: some View {
    Canvas { graphics, _ in
      graphics.withCGContext { Art(c: $0).terrain(site) }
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
    guard size.width > 0, size.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: CGRect(origin: .zero, size: size))
    Art(c: c).tree(
      self, size.width / 2, size.height * 0.92, growth,
      min(size.width / 620, size.height / 540) / self.size)
  }
}
extension Garden {
  func site(_ size: CGSize, _ plot: Int) -> Site {
    Site(
      width: size.width, height: size.height, seed: seed &+ UInt64(clamping: plot) &* 701,
      habitat: habitat, stage: features.count)
  }

  /// Draw into a top-left origin context. Each plot contains up to ten specimens.
  public func draw(in c: CGContext, size: CGSize, plot: Int = 0) {
    guard size.width > 0, size.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: CGRect(origin: .zero, size: size))
    let site = site(size, plot)
    let art = Art(c: c)
    art.sky(site, Light(hour: 12), 0)
    art.terrain(site)
    art.pondDetails(site, time: nil)
    for q in site.layout(specimens(in: plot)) {
      art.bed(q, in: site)
      art.planting(q)
      art.roots(q, in: site)
    }
  }
}
