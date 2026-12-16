import SwiftUI

public struct GardenView: View {
  let garden: Garden
  let plot: Int
  public init(_ garden: Garden, plot: Int = 0) {
    self.garden = garden
    self.plot = plot
  }
  public var body: some View {
    Canvas { graphics, size in
      graphics.withCGContext { garden.draw(in: $0, size: size, plot: plot) }
    }.accessibilityLabel(Text("\(garden.habitat.name), \(garden.specimens(in:plot).count) plants"))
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
  /// Draw into a top-left origin context. Each plot contains up to ten specimens.
  public func draw(in c: CGContext, size: CGSize, plot: Int = 0) {
    guard size.width > 0, size.height > 0 else { return }
    c.saveGState()
    defer { c.restoreGState() }
    c.clip(to: CGRect(origin: .zero, size: size))
    let site = Site(
      width: size.width, height: size.height, seed: seed &+ UInt64(clamping: plot) &* 701,
      habitat: habitat, stage: features.count)
    let art = Art(c: c)
    art.landscape(site)
    for q in site.layout(specimens(in: plot)) {
      art.tree(q.plant, q.x, q.y, q.plant.growth, q.zoom)
    }
  }
}
