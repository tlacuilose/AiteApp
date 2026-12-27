import CanopyKit
import XCTest

// Deliberately use only the public API, as an independent client would.
final class CollectionAPITests: XCTestCase {
  typealias Entry = GardenCollection.Entry

  private func id(_ index: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012X", index))!
  }

  func testUpgradeMatchesOriginalAcrossPlotsAndPendingPreviews() throws {
    let entries = (0..<256).map {
      Entry(id: id($0), growth: Double($0) / 256, planted: $0 % 3 != 0)
    }
    // Reference implementation from the original client, including its ordering behavior.
    let old = entries.map { entry -> Plant in
      let key = entry.id.uuidString.utf8.reduce(UInt64(0)) { ($0 &* 31) &+ UInt64($1) }
      return Plant(id: key, species: Species(rawValue: Int(key % 15))!, growth: entry.growth)
    }
    XCTAssertEqual(Set(old.map(\.species)).count, 15)
    let active = zip(entries, old).filter { $0.0.planted }.map(\.1)
    let prior = Array(active.dropLast(3).reversed())
    for order in [prior, []] {
      var expected = Garden(seed: 42, layoutVersion: .legacy)
      for plant in order + active { expected.plant(plant) }
      let legacy = order.isEmpty ? Data() : try JSONEncoder().encode(order.map(\.id) + [0])
      let imported = GardenCollection(entries, legacyOrder: legacy)
      XCTAssertEqual(imported.garden, expected)
      XCTAssertEqual(entries.compactMap { imported.specimen(for: $0.id) }, old)
      let saved = try XCTUnwrap(imported.snapshot)
      let restored = GardenCollection(entries.reversed(), snapshot: saved, legacyOrder: Data())
      XCTAssertEqual(restored.snapshot, saved)
      XCTAssertEqual(restored.garden, expected)
    }
  }

  func testNewCollectionBalancesFormsAndKeepsAssignmentsThroughReorders() throws {
    let entries = (0..<20).map { Entry(id: id($0), growth: 1, planted: true) }
    let first = GardenCollection(entries)
    XCTAssertEqual(first.garden.plotCount, 2)
    for index in 0..<2 {
      let plot = first.garden.specimens(in: index)
      XCTAssertTrue([.shrub, .understory, .canopy].contains(plot[0].species.form))
      XCTAssertEqual(
        GrowthForm.allCases.map { form in plot.filter { $0.species.form == form }.count },
        [3, 2, 2, 2, 1])
    }
    let next = GardenCollection(entries.reversed(), snapshot: try XCTUnwrap(first.snapshot))
    XCTAssertEqual(first.garden, next.garden)
  }

  func testNewPreviewSurvivesPlantingUndoAndGrowth() throws {
    let old = Entry(id: id(0), growth: 1, planted: true)
    let start = GardenCollection([old], legacyOrder: Data())
    let preview = Entry(id: id(1), growth: 0.3, planted: false)
    let pending = GardenCollection([preview, old], snapshot: start.snapshot)
    XCTAssertEqual(pending.garden, start.garden)
    var expected = try XCTUnwrap(pending.specimen(for: preview.id))
    expected.growth = 1
    let full = Entry(id: preview.id, growth: 1, planted: true)
    let planted = GardenCollection([full, old], snapshot: pending.snapshot)
    XCTAssertEqual(planted.garden.plants, start.garden.plants + [expected])
    let undone = GardenCollection([old, preview], snapshot: planted.snapshot)
    XCTAssertEqual(undone.garden.developmentPoints, planted.garden.developmentPoints)
    XCTAssertEqual(undone.garden.plants, start.garden.plants)
    let removed = GardenCollection([old], snapshot: undone.snapshot)
    XCTAssertNil(removed.specimen(for: preview.id))
    XCTAssertEqual(removed.garden.developmentPoints, planted.garden.developmentPoints)
    XCTAssertEqual(removed.garden.plants, start.garden.plants)
  }

  func testUnknownSnapshotIsNotOverwritten() {
    let entries = [Entry(id: id(0), growth: 1, planted: true)]
    let collection = GardenCollection(entries, snapshot: Data("unreadable".utf8))
    XCTAssertNil(collection.snapshot)
    XCTAssertEqual(collection.garden, GardenCollection(entries, legacyOrder: Data()).garden)
  }
}
