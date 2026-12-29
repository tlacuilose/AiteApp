import XCTest

@testable import CanopyKit

final class ReversalTests: XCTestCase {
  typealias Entry = GardenCollection.Entry

  private let flower = UUID(uuidString: "00000000-0000-0000-0000-000000000004")!
  private let iris = UUID(uuidString: "00000000-0000-0000-0000-000000000007")!

  func testMainSnapshotSurvivesUpgradeUndoEditAndRestart() throws {
    // GardenCollection encoded by 50d7b11. Keep this independent of the current encoder.
    let saved = Data("""
      {"assignments":[{"id":17805558732620058692,"species":8},{"id":17805558732620058695,"species":7}],
       "history":{"awards":{"17805558732620058692":{"plot":0,"points":4},
                            "17805558732620058695":{"plot":0,"points":4}},"habitats":[2]},
       "layout":2,"order":[17805558732620058692,17805558732620058695],"seed":913,"version":3}
      """.utf8)
    let a = Entry(id: flower, growth: 1, planted: true)
    let b = Entry(id: iris, growth: 1, planted: true)
    let upgraded = GardenCollection([b, a], snapshot: saved)
    XCTAssertEqual(upgraded.garden.plants.map(\.species), [.osier, .hydrangea])
    XCTAssertEqual(upgraded.garden.developmentPoints, 8)
    let preview = Entry(id: flower, growth: 1, planted: false)
    let undo = GardenCollection([preview, b], snapshot: try XCTUnwrap(upgraded.snapshot))
    XCTAssertEqual(undo.garden.developmentPoints, 4)
    let tree = Entry(id: iris, progress: 1, completed: true, durationInDays: 200)
    let edit = GardenCollection([preview, tree], snapshot: try XCTUnwrap(undo.snapshot))
    let bytes = try XCTUnwrap(edit.snapshot)
    let restart = GardenCollection([tree, preview], snapshot: bytes)
    XCTAssertEqual(restart.snapshot, bytes)
    XCTAssertEqual(restart.garden.seed, 913)
    XCTAssertEqual(restart.garden.layoutVersion, .regional)
    XCTAssertEqual(restart.garden.habitat, .bank)
    XCTAssertEqual(restart.garden.developmentPoints, 12)
    XCTAssertEqual(restart.specimen(for: flower), upgraded.specimen(for: flower))
    let restored = GardenCollection([a, b], snapshot: bytes)
    XCTAssertEqual(restored.garden.plants, Array(upgraded.garden.plants.reversed()))
    // Main requires a dictionary even when no historical awards are retained.
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
    let history = try XCTUnwrap(json["history"] as? [String: Any])
    XCTAssertTrue(try XCTUnwrap(history["awards"] as? [String: Any]).isEmpty)
  }

  func testBankAcrossRepeatedClaimsUndoAndRestoration() throws {
    var saved: Data?
    var original: ScenePlan?
    for _ in 0..<3 {
      for points in [0, 1, 3, 1, 0, 1, 3, 2, 0] {
        let entries = [
          Entry(id: flower, progress: 1, completed: points & 1 != 0, durationInDays: 2),
          Entry(id: iris, progress: 1, completed: points >= 2, durationInDays: 7),
        ]
        let live = GardenCollection(entries, snapshot: saved, legacyOrder: Data())
        saved = try XCTUnwrap(live.snapshot)
        let restart = GardenCollection(entries.reversed(), snapshot: saved)
        XCTAssertEqual(restart.snapshot, saved)
        XCTAssertEqual(restart.garden, live.garden)
        let garden = restart.garden
        XCTAssertEqual(garden.developmentPoints, points)
        XCTAssertEqual(garden.district(in: 0).points, points)
        let scene = garden.scene(size: CGSize(width: 393, height: 426))
        if points > 0 { XCTAssertEqual(scene.habitat, .bank) }
        if points == 1 {
          if let original { XCTAssertEqual(scene, original) }
          original = scene
        }
        XCTAssertEqual(scene.site.features.contains(.pond), points == 3)
        for (language, word) in [("en", "pond"), ("es", "estanque")] {
          let guide = scene.guide(locale: Locale(identifier: language))
          XCTAssertEqual(guide.summary.contains(word), points == 3)
          XCTAssertEqual(guide.entries.count, garden.plants.count)
        }
      }
    }
  }

  func testStaleAwardsDurationChangesDuplicatesAndDeletion() throws {
    let a = Entry(id: flower, growth: 1, planted: true)
    let b = Entry(id: iris, growth: 1, planted: true)
    let original = GardenCollection([a, b], legacyOrder: Data())
    let plant = try XCTUnwrap(original.specimen(for: iris))
    for version in [2, 3] {
      var json = try XCTUnwrap(
        JSONSerialization.jsonObject(with: XCTUnwrap(original.snapshot)) as? [String: Any])
      json["version"] = version
      json["history"] = [
        "habitats": [Habitat.bank.rawValue],
        "awards": ["99": ["plot": 0, "points": 12], String(plant.id): ["plot": 1, "points": 7]],
      ] as [String: Any]
      let stale = try JSONSerialization.data(withJSONObject: json)
      let deleted = GardenCollection([b, b], snapshot: stale)
      XCTAssertEqual(deleted.garden.plants, [plant])
      XCTAssertEqual(deleted.garden.developmentPoints, 2)
      XCTAssertEqual(deleted.garden.district(in: 0).points, 2)
      XCTAssertTrue(deleted.garden.features.isEmpty)
      let large = Entry(id: iris, progress: 1, completed: true, durationInDays: 200)
      let edited = GardenCollection([b, large], snapshot: deleted.snapshot)
      XCTAssertEqual(edited.garden.developmentPoints, 12)
      XCTAssertTrue(edited.garden.features.contains(.viewingDeck))
      let restored = GardenCollection([b], snapshot: edited.snapshot)
      XCTAssertEqual(restored.garden, deleted.garden)
      XCTAssertEqual(restored.snapshot, deleted.snapshot)
    }
  }

  func testLocalThresholdsInBothDirections() throws {
    let cases: [Habitat: [Int: Set<GardenFeature>]] = [
      .bank: [3: [.pond], 5: [.path, .dragonflies], 8: [.stream], 12: [.viewingDeck],
              18: [.waterLilies, .fish], 28: [.cascade]],
      .woodland: [3: [.ferns], 5: [.path], 8: [.birds], 12: [.bench],
                  18: [.butterflies], 28: [.pavilion]],
      .meadow: [3: [.path, .wildflowers], 5: [.butterflies], 10: [.bench],
                18: [.arbor], 28: [.birds]],
    ]
    for (habitat, thresholds) in cases {
      var garden = Garden(seed: 42)
      let founder = try XCTUnwrap(Species.allCases.first { $0.habitat == habitat })
      garden.plant(Plant(id: 0, species: founder))
      garden.remove(id: 0)
      for boundary in thresholds.keys.sorted() {
        var remaining = boundary - 1
        for species in [Species.alder, .willow, .osier, .iris, .marigold] {
          while remaining >= species.form.contribution {
            garden.plant(Plant(id: UInt64(remaining), species: species))
            remaining -= species.form.contribution
          }
        }
        for delta in [0, 1, 2, 1, 0, 1] {
          for id in 1...2 {
            let plant = Plant(id: UInt64(100 + id), species: .marigold)
            if id <= delta { garden.plant(plant) } else { garden.remove(id: plant.id) }
          }
          garden = try JSONDecoder().decode(Garden.self, from: JSONEncoder().encode(garden))
          let points = boundary - 1 + delta
          XCTAssertEqual(garden.district(in: 0).points, points)
          var expected = Set(thresholds.filter { $0.key <= points }.values.joined())
          if points >= 10 { expected.insert(.fireflies) }
          if points >= 25 { expected.insert(.stonePath) }
          XCTAssertEqual(Set(garden.features), expected)
        }
        for plant in garden.plants { garden.remove(id: plant.id) }
      }
    }
  }

  func testMovingAcrossTwoPlotBoundariesTransfersCurrentContribution() throws {
    let entries = (0...20).map { index in
      Entry(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012X", index))!,
            progress: 1, completed: true,
            durationInDays: index == 10 ? 200 : index == 20 ? 60 : 1)
    }
    let original = GardenCollection(entries, seed: 42)
    XCTAssertEqual((0...2).map { original.garden.district(in: $0).points }, [10, 21, 7])
    let compacted = GardenCollection(entries.dropFirst().reversed(), snapshot: original.snapshot)
    XCTAssertEqual(compacted.garden.plants, Array(original.garden.plants.dropFirst()))
    XCTAssertEqual(compacted.garden.plotCount, 2)
    XCTAssertEqual((0...2).map { compacted.garden.district(in: $0).points }, [21, 16, 0])
    let last = Array(entries.suffix(10))
    let final = GardenCollection(last, snapshot: compacted.snapshot)
    XCTAssertEqual(final.garden.plotCount, 1)
    XCTAssertEqual(final.garden.habitat, original.garden.habitat)
    XCTAssertEqual(final.garden.developmentPoints, 16)
    XCTAssertEqual(final.garden.plants, Array(original.garden.plants.suffix(10)))
    XCTAssertEqual(GardenCollection(last, snapshot: final.snapshot).garden, final.garden)
  }

  func testGlobalBonusesAndPlotCompaction() throws {
    var garden = Garden(seed: 42)
    for n in Array(0...201) + Array((0...200).reversed()) {
      if n > garden.plants.count {
        garden.plant(Plant(id: UInt64(n), species: .marigold))
      } else if let first = garden.plants.first {
        garden.remove(id: first.id)
      }
      garden = try JSONDecoder().decode(Garden.self, from: JSONEncoder().encode(garden))
      XCTAssertEqual(garden.developmentPoints, n)
      XCTAssertEqual(garden.tier.rawValue, [0, 3, 10, 25, 50, 100, 200].last { $0 <= n })
      XCTAssertEqual(garden.plotCount, max(1, (n + 9) / 10))
      for plot in 0..<garden.plotCount {
        XCTAssertEqual(garden.district(in: plot).points, min(10, n - plot * 10))
      }
      for (threshold, feature) in [(3, GardenFeature.pond), (10, .fireflies), (25, .stonePath),
                                   (50, .lanterns), (50, .fish), (100, .cascade), (200, .sanctuary)] {
        XCTAssertEqual(garden.features.contains(feature), n >= threshold)
      }
      if n >= 20 {
        XCTAssertEqual(garden.district(in: 1).features.contains(.glasshouse), n >= 100)
      }
    }
  }
}
