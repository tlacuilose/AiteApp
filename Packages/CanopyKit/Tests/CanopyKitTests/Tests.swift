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
          XCTAssertEqual(garden.district(in: 0).points, (n + 1) * 12)
        }
        for (w, h) in [(393.0, 426.0), (320, 284), (768, 300), (393, 852)] {
          let site = Site(
            width: w, height: h, seed: garden.seed, habitat: habitat,
            features: [.path, .pond, .stream, .viewingDeck, .waterLilies])
          let layout = site.layout(garden.plants)
          XCTAssertEqual(layout.count, 10)
          for p in layout {
            XCTAssertTrue(p.x >= p.radius && p.x <= w - p.radius && p.y < h)
          }
        }
      }
    }
  }

  func testLocalLight() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 19800)!
    let dawn = Light(Date(timeIntervalSince1970: 1800), calendar: calendar)
    XCTAssertEqual(dawn.hour, 6)
    XCTAssertEqual(dawn.warmth, 1)
    XCTAssertEqual(Light(hour: 18).warmth, 1)
    XCTAssertEqual(Light(hour: 12).night, 0)
    XCTAssertEqual(Light(hour: 0).night, 1)
    XCTAssertEqual(Light(hour: 24).arc, Light(hour: 0).arc, accuracy: 0.0001)
    XCTAssertNotEqual(dawn.tint(0, 1, 2, 3), Light(hour: 18).tint(0, 1, 2, 3))
  }

  func testAppendPreservesRootsAcrossHabitatChanges() {
    let size = CGSize(width: 393, height: 426)
    for seed in 0..<20 {
      var garden = Garden(seed: UInt64(seed))
      var previous: [Site.Placement] = []
      for species in [Species.crocus, .iris, .alder, .oak, .magnolia, .dogwood, .snowdrop] {
        garden.plant(Plant(id: UInt64(species.rawValue), species: species))
        let layout = garden.site(size, 0).layout(garden.plants)
        for q in previous { XCTAssertTrue(layout.contains(q)) }
        previous = layout
      }
      for q in previous {
        XCTAssertNotEqual(q.wind(0), q.wind(1))
        XCTAssertLessThan(abs(q.wind(1)), 0.08)
      }
    }
  }

  func testSurfacesDisappearBehindHedge() {
    for (w, h) in [(393, 426), (844, 320), (393, 852)] {
      for seed: UInt64 in [0, 7, 42, 121] {
        func row(_ stage: Int, _ depth: Double) -> Data {
          let site = Site(
            width: Double(w), height: Double(h), seed: seed, habitat: .meadow,
            features: Set([GardenFeature.path, .pond, .stream].prefix(stage)))
          let c = CGContext(
            data: nil, width: w, height: 1, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
          c.translateBy(x: 0, y: -site.ground(depth))
          Art(c: c).terrain(site.plan([]))
          return Data(bytes: c.data!, count: w * 4)
        }
        for (before, after) in [(0, 1), (2, 3)] {
          XCTAssertEqual(row(before, 0), row(after, 0), "Hedge overwritten, seed \(seed)")
          XCTAssertNotEqual(row(before, 0.1), row(after, 0.1), "Missing surface, seed \(seed)")
        }
      }
    }
  }

  func testSoilMaskAndDeckApproach() {
    for seed in 0..<32 {
      for habitat in Habitat.allCases {
        let pond = Site(
          width: 393, height: 426, seed: UInt64(seed), habitat: habitat, features: [.path, .pond])
        let t = pond.walkStart
        for side in [-1.0, 1.0] {
          let end = pt(pond.walkCenter(t) + side * pond.radius(t), pond.ground(t))
          XCTAssertTrue(pond.pond(1.09).contains(end))
        }
        let site = Site(
          width: 393, height: 426, seed: UInt64(seed), habitat: habitat,
          features: [.path, .pond, .stream, .viewingDeck, .waterLilies])
        let c = CGContext(
          data: nil, width: 393, height: 426, bitsPerComponent: 8, bytesPerRow: 393 * 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: 0, y: site.height)
        c.scaleBy(x: 1, y: -1)
        site.clipToSoil(c)
        c.setFillColor(rgb(0xffffff))
        c.fill(CGRect(x: 0, y: 0, width: 393, height: 426))
        func soil(_ x: Double, _ depth: Double) -> Bool {
          let offset = (Int(site.ground(depth)) * 393 + Int(x)) * 4
          return c.data!.load(fromByteOffset: offset, as: UInt8.self) > 0
        }
        XCTAssertFalse(soil(site.trail(0.7), 0.7))
        XCTAssertFalse(soil(site.center * site.width, site.pondCenter))
        XCTAssertFalse(
          soil((site.center + 0.032 * sin(2.5 + site.phase)) * site.width, site.pondCenter / 2))
        XCTAssertTrue(soil(5, 0.7))
        XCTAssertEqual(site.walkStart, site.deckLanding)
        XCTAssertEqual(
          abs(site.trail(site.walkStart) - site.center * site.width), site.width * site.water * 0.9,
          accuracy: 0.0001)
      }
    }
  }

  func testDenseGardensKeepRootsDryAndDeckVisible() {
    for (w, h) in [(393.0, 426.0), (213, 462), (540, 203)] {
      for seed: UInt64 in [42, 574, 781, 843] + Array(0..<24) {
        let site = Site(
          width: w, height: h, seed: seed, habitat: .bank,
          features: [.path, .pond, .stream, .viewingDeck, .waterLilies])
        var dice = Dice(seed: seed)
        let plants = (0..<10).map { i in
          Plant(id: dice.next(), species: Species(rawValue: 9 + i % 6)!)
        }
        let pond = site.pond(1.09)
        let channel = site.stream
        let path = site.walk
        let placements = site.layout(plants)
        XCTAssertEqual(placements.count, plants.count)
        for q in placements {
          let label = "seed \(seed) at \(w) × \(h), \(q.plant.species)"
          for dx in [-0.55, 0, 0.55] {
            let root = pt(q.x + q.radius * dx, q.y)
            XCTAssertFalse(
              pond.contains(root) || channel.contains(root) || path.contains(root), label)
          }
          if q.y >= site.ground(site.pondCenter - site.pondDepth)
            && q.y - 2.1 * q.radius <= site.ground(site.deckLanding)
          {
            XCTAssertGreaterThan(
              abs(q.x - site.center * w) - q.radius, 0.55 * site.water * w, label)
          }
          XCTAssertGreaterThan(min(q.x, w - q.x), q.radius * 1.4, label)
        }
      }
    }
  }

  func testShrubGoalsCreateDistinctBedsWithoutExtraSpecimens() {
    for species in [Species.butterfly, .hydrangea, .osier] {
      for seed in 0..<32 {
        var garden = Garden(seed: UInt64(seed))
        garden.plant(Plant(id: 73, species: species, growth: 0.8))
        let size = CGSize(width: 393, height: 426)
        let first = garden.site(size, 0).layout(garden.plants)[0]
        XCTAssertEqual(garden.developmentPoints, 4)
        XCTAssertGreaterThanOrEqual(first.members.count, 3)
        XCTAssertTrue(
          first.members.allSatisfy { $0.plant.species == species && $0.plant.growth == 0.8 })
        garden.plant(Plant(id: 84, species: species))
        let pair = garden.site(size, 0).layout(garden.plants)
        XCTAssertEqual(garden.plants.count, 2)
        XCTAssertEqual(pair.count, 2)
        XCTAssertTrue(pair.contains(first))
        let distance = hypot(pair[0].x - pair[1].x, 1.95 * (pair[0].y - pair[1].y))
        XCTAssertGreaterThan(distance, 1.45 * (pair[0].radius + pair[1].radius))
      }
    }
  }

  func testCanopyRisesAboveUnderstory() {
    func height(_ species: Species) -> Int {
      var garden = Garden(seed: 42)
      garden.plant(Plant(id: 73, species: species))
      let site = garden.site(CGSize(width: 393, height: 426), 0)
      let q = site.layout(garden.plants)[0]
      XCTAssertEqual(q.members.count, 1)
      let c = CGContext(
        data: nil, width: 393, height: 426, bitsPerComponent: 8,
        bytesPerRow: 393 * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      c.translateBy(x: 0, y: 426)
      c.scaleBy(x: 1, y: -1)
      Art(c: c).planting(q)
      let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
      for i in 0..<(393 * 426) where bytes[i * 4 + 3] > 128 {
        XCTAssertGreaterThan(i / 393, 8)
        return Int(q.y) - i / 393
      }
      XCTFail("Missing tree")
      return 0
    }
    let small = [Species.redbud, .dogwood, .willow].map(height).max()!
    for tree in [Species.oak, .magnolia, .alder] {
      XCTAssertGreaterThan(Double(height(tree)), 1.3 * Double(small), tree.name)
    }
  }

  func testSpeciesHeightIsStableAndIndependentOfGrowth() {
    for species in Species.allCases {
      var heights = Set<Double>()
      for id in 0..<32 {
        let plant = Plant(id: UInt64(id), species: species)
        XCTAssertTrue(species.matureMetres.contains(plant.matureHeight))
        var seedling = plant
        seedling.growth = 0.05
        XCTAssertEqual(plant.matureHeight, seedling.matureHeight)
        heights.insert(plant.matureHeight)
      }
      XCTAssertEqual(heights.count, 32)
    }
  }

  func testCrowdedCanopiesKeepMatureHeight() throws {
    // Compare the actual highest leaf of each tree in a ten-tree layout
    // with its full-size target, even when it was planted last.
    let w = 350
    let h = 380
    let c = try XCTUnwrap(
      CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8,
        bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    c.translateBy(x: 0, y: CGFloat(h))
    c.scaleBy(x: 1, y: -1)
    for (seed, species) in [(674, Species.oak), (727, .magnolia), (780, .alder)] {
      let site = Site(
        width: Double(w), height: Double(h), seed: UInt64(seed), habitat: species.habitat,
        features: [.path, .pond, .stream, .viewingDeck, .waterLilies])
      var dice = Dice(seed: site.seed)
      let plants = (0..<10).map { _ in Plant(id: dice.next(), species: species) }
      let grove = site.layout(plants)
      XCTAssertEqual(grove.count, 10)
      XCTAssertTrue(grove.contains(try XCTUnwrap(site.layout([plants[0]]).first)))
      for q in grove {
        let target = q.plant.projectedHeight(in: site) * (0.93 + 0.22 * q.depth)
        XCTAssertEqual(q.height, target, accuracy: 0.001)
        c.clear(CGRect(x: 0, y: 0, width: w, height: h))
        Art(c: c).planting(q)
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
        let first = try XCTUnwrap((0..<(w * h)).first { bytes[$0 * 4 + 3] > 128 })
        let actual = q.y - Double(first / w)
        XCTAssertEqual(actual, target, accuracy: target * 0.07)
        XCTAssertGreaterThan(actual, Double(h) * 0.39)
        XCTAssertGreaterThan(first / w, 4)
      }
    }
  }

  func testDenseShrubImages() throws {
    var garden = Garden(seed: 42)
    for i in 0..<10 {
      garden.plant(
        Plant(id: UInt64(73 + 11 * i), species: [Species.hydrangea, .butterfly, .osier][i % 3]))
    }
    let site = garden.site(CGSize(width: 393, height: 426), 0)
    for q in site.layout(garden.plants) {
      let bitmap = try XCTUnwrap(q.raster(scale: 2))
      XCTAssertEqual(bitmap.width, Int(q.drawingBounds.width) * 2)
      XCTAssertTrue(q.drawingBounds.contains(pt(q.x, q.y)))
    }
  }
}
