import XCTest

@testable import CanopyKit

final class Tests: XCTestCase {
  func testPropagation() throws {
    var a = Garden(seed: 42)
    var b = Garden(seed: 42)
    for _ in 0..<24 {
      let previous = a.plants.last?.species
      XCTAssertEqual(a.plant(.canopy), b.plant(.canopy))
      XCTAssertNotEqual(previous, a.plants.last?.species)
    }
    XCTAssertEqual(a.plotCount, 3)
    XCTAssertEqual(a.specimens(in: 2).count, 4)
    XCTAssertEqual(try JSONDecoder().decode(Garden.self, from: JSONEncoder().encode(a)), a)
  }
  func testLifecycle() {
    var garden = Garden(seed: 3)
    var p = garden.plant(.perennial, growth: -1)
    XCTAssertEqual(p.growth, 0)
    p.growth = 2
    garden.plant(p)
    XCTAssertEqual(garden.plants.count, 1)
    XCTAssertEqual(garden.plants.first?.growth, 1)
    garden.remove(id: p.id)
    XCTAssertTrue(garden.plants.isEmpty)
  }
  func testAutomaticLayering() {
    for seed in 0..<30 {
      var g = Garden(seed: UInt64(seed))
      for _ in 0..<20 { g.plant() }
      for plot in 0..<2 {
        XCTAssertEqual(Set(g.specimens(in: plot).map { $0.species.form }), Set(GrowthForm.allCases))
      }
    }
  }
  func testLayouts() {
    for habitat in Habitat.allCases {
      for seed in 0..<20 {
        var garden = Garden(seed: UInt64(seed))
        for n in 0..<10 {
          garden.plant(Plant(id: UInt64(n), species: Species(rawValue: 12 + habitat.rawValue)!))
          XCTAssertEqual(garden.features.count, habitat.stage(n + 1))
        }
        for (w, h) in [(393.0, 426.0), (320, 284), (768, 300), (393, 852)] {
          let site = Site(width: w, height: h, seed: garden.seed, habitat: habitat, stage: 5)
          let layout = site.layout(garden.plants)
          XCTAssertEqual(layout.count, 10)
          for p in layout {
            XCTAssertTrue(p.x >= p.radius && p.x <= w - p.radius && p.y < h)
          }
        }
      }
    }
  }
}
