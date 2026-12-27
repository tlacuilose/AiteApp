import ImageIO
import XCTest

@testable import CanopyKit

final class GuideTests: XCTestCase {
  let size = CGSize(width: 393, height: 426)
  let english = Locale(identifier: "en_US")
  let spanish = Locale(identifier: "es_MX")

  func testEveryProfileHasACreditedOfflinePhotoAndTranslatedNotes() throws {
    var files = Set<URL>()
    for species in Species.allCases {
      var garden = Garden(seed: 8)
      garden.plant(Plant(id: 1, species: species))
      let scene = garden.scene(size: size)
      let guide = scene.guide(locale: spanish)
      let entry = try XCTUnwrap(guide.entries.first)
      XCTAssertNotEqual(entry.description, species.notes.description)
      XCTAssertNotEqual(entry.name, species.name)
      XCTAssertTrue(guide.summary.contains(entry.name))
      XCTAssertEqual(entry.latin, species.latin)
      XCTAssertFalse(entry.photograph.author.isEmpty)
      let url = try XCTUnwrap(entry.photograph.url)
      XCTAssertTrue(files.insert(url).inserted)
      let image = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
      XCTAssertNotNil(
        CGImageSourceCreateThumbnailAtIndex(
          image, 0,
          [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 128,
          ] as CFDictionary))
    }
  }

  func testGuideTracksOnlyVisiblePlantingsAndPreservesIdentity() throws {
    let pending = GardenCollection.Entry(id: UUID(), growth: 0.8, planted: false)
    let preview = GardenCollection([pending])
    XCTAssertTrue(preview.garden.scene(size: size).guide().entries.isEmpty)
    var garden = Garden(seed: 7)
    for id in 1...12 { garden.plant(Plant(id: UInt64(id), species: .crocus)) }
    let guide = garden.scene(size: size, plot: 1).guide(locale: english)
    XCTAssertEqual(Set(guide.entries.map(\.id)), [11, 12])
    XCTAssertTrue(guide.summary.contains("2 plantings"))
    garden.remove(id: 11)
    let updated = garden.scene(size: size, plot: 1).guide(locale: english)
    XCTAssertEqual(updated.entries.map(\.id), [12])
    XCTAssertFalse(updated.summary.contains("2 plantings"))
  }

  func testNarrativeReflectsRealizedSceneAndIsRepeatable() {
    var garden = Garden(seed: 19)
    garden.plant(Plant(id: 1, species: .alder))
    let open = garden.scene(size: size).guide(locale: english)
    XCTAssertTrue(open.summary.contains("viewing deck"))
    let midnight = Calendar.current.startOfDay(for: Date())
    let night = garden.scene(size: size).guide(locale: english, at: midnight)
    XCTAssertTrue(night.summary.contains("Fireflies"))
    XCTAssertFalse(night.summary.contains("Dragonflies"))
    let blocked = GardenViewport(exclusions: [CGRect(x: 0, y: 0, width: 1, height: 1)])
    let scene = garden.scene(size: size, viewport: blocked)
    let guide = scene.guide(locale: english)
    XCTAssertEqual(guide, garden.scene(size: size, viewport: blocked).guide(locale: english))
    XCTAssertEqual(guide.entries, open.entries)
    XCTAssertFalse(guide.summary.contains("viewing deck"))
    XCTAssertFalse(guide.summary.contains("Dragonflies"))
    XCTAssertNotEqual(guide.summary, scene.guide(locale: spanish).summary)
  }
}
