import ImageIO
import SwiftUI

/// The reader follows the same plot index and geometry as GardenPager.
public struct GardenGuideView: View {
  private let garden: Garden
  private let size: CGSize
  private let viewport: GardenViewport
  @Binding private var plot: Int
  @Environment(\.locale) private var locale

  public init(
    _ garden: Garden, size: CGSize, viewport: GardenViewport = .full,
    plot: Binding<Int> = .constant(0)
  ) {
    self.garden = garden
    self.size = size
    self.viewport = viewport
    _plot = plot
  }

  public var body: some View {
    let index = min(max(0, plot), garden.plotCount - 1)
    let language = GuideLanguage(locale)
    let guide = garden.scene(size: size, plot: index, viewport: viewport).guide(
      locale: locale, at: Date())
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 22) {
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text(guide.tier).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Spacer()
            if garden.plotCount > 1 {
              Menu {
                ForEach(0..<garden.plotCount, id: \.self) { i in
                  Button(language("Plot %lld", i + 1)) { plot = i }
                }
              } label: {
                HStack {
                  Text(language("Plot %lld", index + 1))
                  Image(systemName: "chevron.down")
                }
                .font(.subheadline.weight(.medium))
              }
              .accessibilityIdentifier("guidePlots")
            }
          }
          Text(guide.habitat).font(.system(.largeTitle, design: .serif).bold())
            .accessibilityAddTraits(.isHeader)
          Text(guide.summary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("guideSummary")
        }
        ForEach(guide.entries) { entry in
          GuideCard(entry: entry, language: language)
        }
      }.padding(20)
    }.id(index)
  }
}

private struct GuideCard: View {
  let entry: GardenGuide.Entry
  let language: GuideLanguage
  @State private var image: CGImage?
  @State private var expanded = false

  var body: some View {
    let photo = entry.photograph
    let range = entry.matureHeightInMetres
    VStack(alignment: .leading, spacing: 10) {
      Divider().padding(.bottom, 6)
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text(entry.name).font(.title2.bold()).accessibilityAddTraits(.isHeader)
          Text(entry.latin).font(.system(.body, design: .serif).italic()).foregroundStyle(
            .secondary)
        }
        Spacer()
        PlantIcon(entry.plant).frame(width: 58, height: 58).accessibilityHidden(true)
      }
      Button {
        expanded.toggle()
      } label: {
        let ratio = image.map { CGFloat($0.width) / CGFloat($0.height) } ?? 1.65
        Color.secondary.opacity(0.1).aspectRatio(expanded ? ratio : 1.65, contentMode: .fit)
          .overlay {
            if let image {
              Image(decorative: image, scale: 1).resizable().scaledToFill()
            }
          }
          .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
          .overlay(alignment: .bottomTrailing) {
            Image(
              systemName: expanded
                ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
            )
            .font(.caption.bold()).foregroundStyle(.white).padding(9).background(
              .black.opacity(0.5), in: Circle()
            ).padding(10)
          }
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(
        language(expanded ? "Collapse photo of %@" : "Show full photo of %@", entry.name)
      )
      .accessibilityIdentifier("guidePhoto")
      .task(id: photo.url) {
        image = nil
        guard let url = photo.url else { return }
        let result = await thumbnail(url)
        if !Task.isCancelled { image = result }
      }
      if expanded {
        Text(verbatim: photo.title).font(.caption).foregroundStyle(.secondary)
      }
      Text([entry.form, entry.position].joined(separator: " · ")).font(
        .subheadline.weight(.semibold)
      ).foregroundStyle(.secondary)
      Text(entry.description).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
      Text(
        language("Mature height") + "  " + range.lowerBound.formatted() + "–"
          + range.upperBound.formatted() + " m"
      )
      .font(.subheadline).foregroundStyle(.secondary)
      HStack {
        Link(language("Photo by %@", photo.author), destination: photo.source)
        Spacer()
        Link(photo.license, destination: photo.licenseURL)
      }.font(.caption).padding(.vertical, 4)
    }
  }

  // Downsample the original at decode time, away from the UI actor.
  private nonisolated func thumbnail(_ url: URL) async -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(
      source, 0,
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: 1200,
      ] as CFDictionary)
  }
}
