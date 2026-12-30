import SwiftUI

extension GardenCollection {
  @ViewBuilder public func icon(for id: UUID) -> some View {
    if let plant = specimen(for: id) {
      PlantIcon(plant).scaleEffect(0.6 + 0.1 * CGFloat(plant.species.form.rawValue))
    }
  }
}

public struct PlantIcon: View {
  let plant: Plant

  public init(_ plant: Plant) { self.plant = plant }

  public var body: some View {
    Canvas { graphics, size in
      graphics.withCGContext { draw(in: $0, size: size) }
    }
  }

  func draw(in context: CGContext, size: CGSize) {
    context.saveGState()
    defer { context.restoreGState() }
    let bounds = Self.visibleBounds(of: plant)
    let scale = plant.iconExtent * min(size.width / bounds.width, size.height / bounds.height)
    context.clip(to: CGRect(origin: .zero, size: size))
    context.translateBy(x: size.width / 2, y: size.height / 2)
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -bounds.midX, y: -bounds.midY)
    plant.draw(in: context, size: Self.sampleSize, shadow: false)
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
    plant.draw(in: mask, size: sampleSize, shadow: false)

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

  /// A single seamless panel, with native paging when the collection spans multiple plots.
  public struct GardenPager: View {
    let garden: Garden
    private let pageLabel: Text?
    private let viewport: GardenViewport
    private let selection: Binding<Int>?
    @Environment(\.locale) private var locale
    @State private var localPage = 0
    public init(_ garden: Garden, pageLabel: Text? = nil, avoiding overlay: CGRect? = nil) {
      self.init(
        garden, pageLabel: pageLabel,
        viewport: GardenViewport(exclusions: overlay.map { [$0] } ?? []))
    }
    public init(
      _ garden: Garden, pageLabel: Text? = nil, viewport: GardenViewport,
      selection: Binding<Int>? = nil
    ) {
      self.selection = selection
      self.viewport = viewport
      self.garden = garden
      self.pageLabel = pageLabel
    }

    private func pageView(_ index: Int) -> GardenView {
      var view = GardenView(garden, plot: index, viewport: viewport)
      view.selected = garden.plotCount == 1 || (selection?.wrappedValue ?? localPage) == index
      return view
    }

    @ViewBuilder private func page(_ index: Int) -> some View {
      let view = pageView(index)
      if let pageLabel {
        TimelineView(.everyMinute) { tick in
          let light = Light(tick.date)
          let phase = light.moonVisible ? light.lunarPhase?.name(GuideLanguage(locale)) : nil
          view.accessibilityElement(children: .ignore).accessibilityLabel(pageLabel)
            .accessibilityValue(Text(verbatim: phase ?? ""))
        }
      } else {
        view
      }
    }

    public var body: some View {
      if garden.plotCount == 1 {
        page(0)
      } else {
        #if os(iOS)
        TabView(selection: selection ?? $localPage) {
          ForEach(0..<garden.plotCount, id: \.self) { index in
            page(index).ignoresSafeArea(.container, edges: .top).tag(index)
          }
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        #else
        let current = selection ?? $localPage
        let index = min(current.wrappedValue, garden.plotCount - 1)
        page(index)
          .overlay(alignment: .topTrailing) {
            Stepper(value: current, in: 0...(garden.plotCount - 1)) {
              HStack {
                pageLabel
                Text(verbatim: "\(index + 1) / \(garden.plotCount)")
              }
            }
            .fixedSize().padding(8).background(.regularMaterial, in: Capsule()).padding()
          }
        #endif
      }
    }
  }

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

private struct ForegroundBounds: PreferenceKey {
  static var defaultValue: [Anchor<CGRect>] { [] }
  static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
    value.append(contentsOf: nextValue())
  }
}

extension View {
  /// Measure host content without a state update, a screen-size assumption or a layout loop.
  public func gardenExclusion() -> some View {
    anchorPreference(key: ForegroundBounds.self, value: .bounds) { [$0] }
  }

  public func gardenBackground<Background: View>(
    padding: CGFloat = 4, @ViewBuilder content: @escaping (GardenViewport) -> Background
  ) -> some View {
    backgroundPreferenceValue(ForegroundBounds.self) { anchors in
      GeometryReader { proxy in
        let transform = CGAffineTransform(
          scaleX: 1 / max(1, proxy.size.width), y: 1 / max(1, proxy.size.height))
        let rects = anchors.map {
          proxy[$0].insetBy(dx: -padding, dy: -padding).applying(transform)
        }
        content(GardenViewport(exclusions: rects))
      }
    }
  }
}
