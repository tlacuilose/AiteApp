import XCTest

@testable import CanopyKit

final class MotionTests: XCTestCase {
  func testPauseDoesNotAccumulateBackgroundTime() {
    var clock = MotionClock()
    clock.running(true, at: 10)
    clock.running(true, at: 12)
    clock.running(false, at: 14)
    XCTAssertEqual(clock.elapsed(at: 500), 4)
    clock.running(true, at: 550)
    XCTAssertEqual(clock.elapsed(at: 551), 5)
  }

  func testSweptBoundsAndFlowerContact() {
    var lands = 0
    var passes = 0
    for habitat in Habitat.allCases {
      for seed in 0..<12 {
        let features = GardenDistrict(habitat: habitat, points: 50, tier: .reserve).features
        let s = Site(
          width: 393, height: 426, seed: UInt64(seed), habitat: habitat, features: Set(features),
          layoutVersion: .regional)
        let p = s.plan([], areas: GardenViewport.centered.pixels(CGSize(width: 393, height: 426)))
        let birds = p.visitors.contains { $0.kind == .birds }
        for item in p.visitors {
          if item.kind == .birds && item.bounds.width > 44 * item.scale { passes += 1 }
          if let landing = item.landing {
            lands += 1
            var found = false
            s.borderGeometry(bed: { _, _, _ in }) { _, tip, _, _ in
              if tip == landing { found = true }
            }
            XCTAssertTrue(found)
            let rest = MotionFrame(s, time: nil, light: Light(hour: 12)).pose(item, hasBird: birds)
            XCTAssertEqual(rest.x, landing.x, accuracy: 0.0001)
            XCTAssertEqual(rest.y + 3 * item.scale, landing.y, accuracy: 0.0001)
          }
          for tick in 0..<480 {
            let frame = MotionFrame(s, time: Double(tick) / 15, light: Light(hour: 12))
            let pose = frame.pose(item, hasBird: birds)
            let u = item.scale
            let box = CGRect(x: pose.x - 8 * u, y: pose.y - 5 * u, width: 16 * u, height: 10 * u)
            XCTAssertTrue(item.bounds.contains(box))
            XCTAssertFalse(p.areas.exclusions.contains { $0.intersects(box) })
          }
        }
      }
    }
    XCTAssertGreaterThan(lands, 0)
    XCTAssertGreaterThan(passes, 0)
  }

  func testFireflySpacingAtNightAndWrap() {
    for seed in 0..<12 {
      let s = Site(
        width: 320, height: 284, seed: UInt64(seed), habitat: .meadow, features: [.fireflies])
      let p = s.plan([])
      XCTAssertFalse(p.lights.isEmpty)
      for tick in 0...260 {
        let f = MotionFrame(s, time: Double(tick) / 20, light: Light(hour: 20))
        var busy = [CGRect]()
        for light in p.lights {
          let pose = f.glow(light)
          guard pose.opacity > 0 else { continue }
          let r = 6 * light.scale
          XCTAssertTrue(
            light.bounds.contains(CGRect(x: pose.x - r, y: pose.y - r, width: r * 2, height: r * 2))
          )
          XCTAssertFalse(busy.contains { $0.intersects(light.bounds) })
          busy.append(light.bounds)
        }
        XCTAssertLessThanOrEqual(busy.count, 3)
      }
    }
  }

  func testWindAndPoseReproducibility() throws {
    var garden = Garden(seed: 23)
    for (i, species) in Species.allCases.prefix(10).enumerated() {
      garden.plant(Plant(id: UInt64(i + 1), species: species))
    }
    let p = garden.scene(size: CGSize(width: 393, height: 426))
    let still = MotionFrame(p.site, time: nil, light: Light(hour: 12))
    XCTAssertFalse(p.placements.isEmpty)
    for q in p.placements {
      XCTAssertTrue(still.transform(q).isIdentity)
      for i in 0..<90 {
        let f = MotionFrame(p.site, time: Double(i) / 4, light: Light(hour: 12))
        let pivot = CGPoint(x: q.x, y: f.pivot(q))
        XCTAssertEqual(pivot.applying(f.transform(q)).x, q.x, accuracy: 0.0001)
        XCTAssertLessThan(abs(f.bend(q)), q.plant.tier < 2 ? 0.08 : 0.031)
      }
    }
    func pixels(_ t: Double) throws -> Data {
      let c = try XCTUnwrap(
        CGContext(
          data: nil, width: 393, height: 426, bitsPerComponent: 8, bytesPerRow: 0,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      p.draw(in: c, moment: GardenMoment(seconds: t, hour: 21))
      return Data(bytes: try XCTUnwrap(c.data), count: c.bytesPerRow * c.height)
    }
    let first = try pixels(1.2)
    XCTAssertNotEqual(first, try pixels(4.2))
    XCTAssertEqual(first, try pixels(1.2))
  }
}
