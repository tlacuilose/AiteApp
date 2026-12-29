import XCTest

@testable import CanopyKit

final class DevelopmentTests: XCTestCase {
  func testDurationAndTierBoundaries() {
    for (days, expected) in [
      (0.0, 1), (3.99, 1), (4, 2), (13.99, 2), (14, 4), (59.9, 4),
      (60, 7), (179.9, 7), (180, 12), (.infinity, 1), (.nan, 1),
    ] {
      XCTAssertEqual(GrowthForm(durationInDays: days).contribution, expected)
    }
    var garden = Garden(seed: 42)
    for n in 0...202 {
      XCTAssertEqual(garden.developmentPoints, n)
      XCTAssertEqual(garden.tier.rawValue, [0, 3, 10, 25, 50, 100, 200].last { $0 <= n })
      garden.plant(Plant(id: UInt64(n), species: .snowdrop))
    }
  }

  func testVersionOneUpgradeUndoDeletionAndReplay() throws {
    let id = UUID()
    let first = GardenCollection.Entry(id: id, progress: 1, completed: true, durationInDays: 60)
    let source = GardenCollection([first], legacyOrder: Data())
    var old = try XCTUnwrap(
      JSONSerialization.jsonObject(with: XCTUnwrap(source.snapshot)) as? [String: Any])
    old["layout"] = nil
    old["seed"] = nil
    old["history"] = nil
    old["version"] = 1
    let migrated = GardenCollection(
      [first], snapshot: try JSONSerialization.data(withJSONObject: old))
    XCTAssertEqual(migrated.garden, source.garden)
    XCTAssertEqual(migrated.garden.developmentPoints, 7)
    let undo = GardenCollection(
      [.init(id: id, progress: 0, completed: false, durationInDays: 180)],
      snapshot: migrated.snapshot)
    XCTAssertTrue(undo.garden.plants.isEmpty)
    let deleted = GardenCollection([], snapshot: undo.snapshot)
    let replay = GardenCollection(
      [.init(id: id, progress: 1, completed: true, durationInDays: 180)],
      snapshot: deleted.snapshot)
    for garden in [undo.garden, deleted.garden, replay.garden] {
      XCTAssertEqual(garden.habitat, migrated.garden.habitat)
    }
    for garden in [undo.garden, deleted.garden] {
      XCTAssertEqual(garden.developmentPoints, 0)
    }
    XCTAssertEqual(replay.garden.developmentPoints, 12)
    XCTAssertEqual(replay.garden.plants.first?.species.form, .canopy)
    old["version"] = 4
    XCTAssertNil(
      GardenCollection([first], snapshot: try JSONSerialization.data(withJSONObject: old)).snapshot)
  }

  func testPlotsDevelopIndependentlyAndKeepFoundingHabitat() throws {
    var g = Garden(seed: 42)
    for i in 0..<10 { g.plant(Plant(id: UInt64(i), species: .alder)) }
    let first = g.district(in: 0)
    XCTAssertTrue(first.features.contains(.viewingDeck))
    g.plant(Plant(id: 10, species: .marigold))
    let next = g.district(in: 1)
    XCTAssertNotEqual(first.habitat, next.habitat)
    XCTAssertTrue(next.features.isEmpty)
    XCTAssertEqual(next.points, 1)
    for i in 0..<10 { g.remove(id: UInt64(i)) }
    XCTAssertEqual(g.plotCount, 1)
    XCTAssertEqual(g.habitat, first.habitat)
    XCTAssertEqual(g.district(in: 0).points, 1)
    XCTAssertTrue(g.features.isEmpty)
    XCTAssertEqual(try JSONDecoder().decode(Garden.self, from: JSONEncoder().encode(g)), g)
    let replacement = g.plant()
    XCTAssertEqual(g.developmentPoints, 1 + replacement.species.form.contribution)
  }

  func testProceduralComposition() {
    var rendered = Set<GardenFeature>()
    for (w, h) in [(393.0, 426.0), (213, 462), (844, 320), (320, 284)] {
      for habitat in Habitat.allCases {
        for seed in 0..<12 {
          let district = GardenDistrict(habitat: habitat, points: 50, tier: .reserve)
          let site = Site(
            width: w, height: h, seed: UInt64(seed), habitat: habitat,
            features: Set(district.features))
          var dice = Dice(seed: UInt64(seed))
          let plants = (0..<(seed % 2 == 0 ? 10 : 3)).map { i in
            Plant(id: dice.next(), species: Species.allCases[(i + seed) % Species.allCases.count])
          }
          let layout = site.layout(plants)
          let plan = site.plan(layout)
          XCTAssertEqual(plan, site.plan(layout))
          let overlay = CGRect(x: w * 0.12, y: h * 0.32, width: w * 0.76, height: h * 0.35)
          let reserved = site.plan(layout, avoiding: overlay)
          for item in reserved.structures + reserved.visitors {
            XCTAssertFalse(overlay.intersects(item.bounds))
          }
          let frame = CGRect(x: 0, y: 0, width: w, height: h)
          var blocked = layout.flatMap(\.occupied)
          for item in plan.structures + plan.visitors {
            rendered.insert(item.kind)
            XCTAssertTrue(frame.contains(item.bounds))
            XCTAssertFalse(blocked.contains { $0.intersects(item.bounds) })
            blocked.append(item.bounds)
          }
          for item in plan.structures {
            for i in 0...32 {
              let y = item.bounds.minY + item.bounds.height * Double(i) / 32
              let t = (y / h - site.horizon) / (1 - site.horizon)
              let gap = abs(site.walkCenter(t) - item.x) - site.radius(t)
              XCTAssertGreaterThan(gap, item.bounds.width / 2)
            }
          }
          if habitat == .bank {
            XCTAssertEqual(
              site.deckPoint(0, 0), pt(site.walkCenter(site.walkStart), site.ground(site.walkStart))
            )
            for side in [-1.0, 1] {
              XCTAssertTrue(site.pond().contains(site.deckPoint(1, side)))
              XCTAssertTrue(frame.contains(site.deckPoint(0, side)))
            }
          }
        }
      }
    }
    XCTAssertTrue(
      rendered.isSuperset(of: [
        .glasshouse, .pavilion, .lanterns, .dragonflies, .birds, .butterflies,
      ]))
  }
}
