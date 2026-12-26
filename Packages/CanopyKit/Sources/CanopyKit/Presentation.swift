import SwiftUI

public struct PlantIcon: View {
  let plant: Plant

  public init(_ plant: Plant) { self.plant = plant }

  public var body: some View {
    Canvas { graphics, size in
      graphics.withCGContext { context in
        let bounds = Self.visibleBounds(of: plant)
        let scale = 0.9 * min(size.width / bounds.width, size.height / bounds.height)
        context.clip(to: CGRect(origin: .zero, size: size))
        context.translateBy(x: size.width / 2, y: size.height / 2)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -bounds.midX, y: -bounds.midY)
        plant.draw(in: context, size: Self.sampleSize)
      }
    }
  }

  // Measure a small opacity mask, then redraw the original artwork at display resolution.
  private static let sampleSize = CGSize(width: 128, height: 128)

  private static func visibleBounds(of plant: Plant) -> CGRect {
    let side = Int(sampleSize.width)
    let full = CGRect(origin: .zero, size: sampleSize)
    guard
      let mask = CGContext(
        data: nil, width: side, height: side, bitsPerComponent: 8,
        bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
      let pixels = mask.data?.assumingMemoryBound(to: UInt8.self)
    else { return full }
    defer { withExtendedLifetime(mask) {} }
    mask.clear(full)
    mask.translateBy(x: 0, y: sampleSize.height)
    mask.scaleBy(x: 1, y: -1)
    plant.draw(in: mask, size: sampleSize)

    // Ignore the faint ground shadow so it doesn't shrink a narrow seedling.
    var left = side
    var top = side
    var right = -1
    var bottom = -1
    for y in 0..<side {
      for x in 0..<side where pixels[(y * side + x) * 4 + 3] > 96 {
        left = min(left, x)
        right = max(right, x)
        top = min(top, y)
        bottom = max(bottom, y)
      }
    }
    guard right >= left else { return full }
    return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
      .insetBy(dx: -1, dy: -1)
  }
}

#if os(iOS)
  /// A single seamless panel, with native paging when the collection spans multiple plots.
  public struct GardenPager: View {
    let garden: Garden
    private let pageLabel: Text?
    public init(_ garden: Garden, pageLabel: Text? = nil) {
      self.garden = garden
      self.pageLabel = pageLabel
    }

    @ViewBuilder private func page(_ index: Int) -> some View {
      let view = GardenView(garden, plot: index)
      if let pageLabel {
        view.accessibilityElement(children: .ignore).accessibilityLabel(pageLabel)
      } else {
        view
      }
    }

    public var body: some View {
      if garden.plotCount == 1 {
        page(0)
      } else {
        TabView {
          ForEach(0..<garden.plotCount, id: \.self) { index in
            page(index)
          }
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
      }
    }
  }
#endif

/// Continues a garden into a host surface, or fades the garden's lower edge into it.
public struct GardenBlend: View {
  private let bottom: Color?
  public init(backgroundTo bottom: Color? = nil) { self.bottom = bottom }

  public var body: some View {
    TimelineView(.everyMinute) { frame in
      let ground = GardenView.foregroundColor(at: frame.date)
      if let bottom {
        LinearGradient(colors: [ground, ground, bottom], startPoint: .top, endPoint: .bottom)
      } else {
        LinearGradient(
          stops: [.init(color: .clear, location: 0.88), .init(color: ground, location: 1)],
          startPoint: .top, endPoint: .bottom)
      }
    }
    .allowsHitTesting(false)
  }
}
