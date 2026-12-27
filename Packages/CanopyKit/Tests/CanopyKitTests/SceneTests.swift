import XCTest

@testable import CanopyKit

final class SceneTests: XCTestCase {
  private let phone = CGSize(width: 393, height: 426)
  private func garden(_ habitat: Habitat, seed: UInt64 = 42, version: GardenLayout = .regional)
    -> Garden
  {
    var g = Garden(seed: seed, layoutVersion: version)
    for (i, form) in [
      GrowthForm.groundcover, .perennial, .groundcover, .perennial, .shrub,
      .understory, .shrub, .groundcover, .canopy, .understory,
    ].enumerated() {
      let species = Species.allCases.first { $0.form == form && $0.habitat == habitat }!
      g.plant(Plant(id: UInt64(i + 1), species: species))
    }
    for i in 11...16 { g.plant(Plant(id: UInt64(i), species: .oak)) }
    return g
  }

  func testVersionedLandscapeAndIndependentSnapshotFormat() throws {
    let records = (0..<12).map { _ in
      GardenCollection.Entry(id: UUID(), progress: 1, completed: true, durationInDays: 14)
    }
    let original = GardenCollection(records, seed: 913)
    let saved = try XCTUnwrap(original.snapshot)
    let replay = GardenCollection(records.reversed(), snapshot: saved, seed: 111)
    XCTAssertEqual(replay.snapshot, saved)
    XCTAssertEqual(original.garden.scene(size: phone), replay.garden.scene(size: phone))
    XCTAssertEqual(replay.garden.seed, 913)
    XCTAssertNotEqual(
      replay.garden.scene(size: phone).site.phase,
      replay.garden.reseeded(111).scene(size: phone).site.phase)
    var json = try XCTUnwrap(JSONSerialization.jsonObject(with: saved) as? [String: Any])
    json["layout"] = 999
    XCTAssertNil(
      GardenCollection(records, snapshot: try JSONSerialization.data(withJSONObject: json)).snapshot
    )
    json["version"] = 2
    json["layout"] = nil
    json["seed"] = nil
    let migrated = GardenCollection(
      records, snapshot: try JSONSerialization.data(withJSONObject: json))
    XCTAssertEqual(migrated.garden.seed, 42)
    XCTAssertEqual(migrated.garden.layoutVersion, .legacy)
    XCTAssertEqual(migrated.garden.plants, original.garden.plants)
    XCTAssertEqual(migrated.garden.developmentPoints, original.garden.developmentPoints)
    XCTAssertEqual(
      GardenCollection(records, snapshot: migrated.snapshot).snapshot, migrated.snapshot)
    let fresh = GardenCollection([], legacyOrder: Data(), seed: 873)
    XCTAssertEqual(GardenCollection(records, snapshot: fresh.snapshot).garden.seed, 873)
    XCTAssertEqual(fresh.garden.layoutVersion, .regional)
  }

  func testVisibleWaterFeaturesAndFullyBlockedFallback() {
    for size in [phone, CGSize(width: 402, height: 437), CGSize(width: 440, height: 478)] {
      for version in [GardenLayout.legacy, .regional] {
        var flights = 0
        for seed in 0..<12 {
          let g = garden(.bank, seed: UInt64(seed), version: version)
          let scene = g.scene(size: size, viewport: .centered)
          if scene.visitors.contains(where: { $0.kind == .dragonflies }) { flights += 1 }
          let overlay = scene.areas.exclusions[0]
          for item in scene.visitors + scene.structures + scene.lights {
            XCTAssertFalse(overlay.intersects(item.bounds))
          }
          if version == .regional {
            XCTAssertNotNil(scene.deckBounds)
            XCTAssertFalse(overlay.intersects(scene.deckBounds ?? .null))
          } else {
            XCTAssertNil(scene.deckBounds)
            XCTAssertEqual(scene.site.walkStart, scene.site.pondCenter)
          }
          XCTAssertEqual(g.scene(size: size).placements, scene.placements)
        }
        XCTAssertGreaterThan(flights, 0)
      }
    }
    let blocked = GardenViewport(exclusions: [CGRect(x: 0, y: 0, width: 1, height: 1)])
    for habitat in Habitat.allCases {
      let scene = garden(habitat).scene(size: phone, viewport: blocked)
      XCTAssertTrue(scene.visitors.isEmpty && scene.structures.isEmpty && scene.lights.isEmpty)
      XCTAssertNil(scene.deckBounds)
      XCTAssertTrue(scene.decisions.allSatisfy { !$0.placed && ($0.rejected[.overlay] ?? 0) > 0 })
    }
  }

  func testStableRegionalRootsAndDryGroundAcrossUnlocks() {
    for h in Habitat.allCases {
      var g = Garden(seed: 53)
      var previous: [Site.Placement] = []
      for plant in garden(h).plants {
        g.plant(plant)
        let scene = g.scene(size: phone, viewport: .centered)
        XCTAssertEqual(scene.site.reservesWater, h == .bank)
        for q in previous { XCTAssertTrue(scene.placements.contains(q)) }
        previous = scene.placements
        for q in previous {
          let base = pt(q.x, q.y)
          XCTAssertFalse(scene.site.walk.contains(base))
          if h == .bank {
            XCTAssertFalse(scene.site.pond(1.09).contains(base))
            XCTAssertFalse(scene.site.stream.contains(base))
          }
        }
      }
    }
  }

  func testPlanParityDepthAndSharedApproaches() throws {
    let g = garden(.meadow)
    let plan = g.scene(size: phone, viewport: .centered)
    XCTAssertEqual(plan.layers.map(\.depth), plan.layers.map(\.depth).sorted())
    XCTAssertEqual(Set(plan.layers.map(\.id)).count, plan.layers.count)
    let approach = try XCTUnwrap(plan.approaches.first)
    XCTAssertTrue(
      plan.site.walk.contains(pt(approach.minX, approach.midY))
        || plan.site.walk.contains(pt(approach.maxX, approach.midY)))
    func pixels(_ draw: (CGContext) -> Void) throws -> Data {
      let c = try XCTUnwrap(
        CGContext(
          data: nil, width: 393, height: 426, bitsPerComponent: 8, bytesPerRow: 393 * 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      c.translateBy(x: 0, y: 426)
      c.scaleBy(x: 1, y: -1)
      draw(c)
      return Data(bytes: try XCTUnwrap(c.data), count: 393 * 426 * 4)
    }
    let a = try pixels { plan.draw(in: $0) }
    let b = try pixels { g.draw(in: $0, size: phone, viewport: .centered) }
    XCTAssertTrue(a == b)
    let mask = try pixels { c in
      plan.site.clipToSoil(c, approaches: plan.approaches)
      c.setFillColor(rgb(0xffffff))
      c.fill(CGRect(origin: .zero, size: phone))
    }
    XCTAssertEqual(mask[(Int(approach.midY) * 393 + Int(approach.midX)) * 4 + 3], 0)
  }

  func testIndependentFlightsAndStableFeasibleAnchor() throws {
    var site = garden(.meadow).site(phone, 0)
    let base = site.plan([])
    let bird = try XCTUnwrap(base.visitors.first { $0.kind == .birds })
    let building = try XCTUnwrap(base.structures.first)
    site.features.remove(.butterflies)
    let extra = Site.Placement(
      plant: Plant(id: 1, species: .crocus), x: 22, y: 360, zoom: 1, radius: 4, height: 8)
    let changed = site.plan([extra])
    XCTAssertTrue(changed.visitors.contains(bird))
    XCTAssertTrue(changed.structures.contains(building))
  }
}
