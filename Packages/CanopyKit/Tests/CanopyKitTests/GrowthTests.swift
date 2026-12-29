import CoreGraphics
import XCTest

@testable import CanopyKit

final class GrowthTests: XCTestCase {
  func testMilestones() {
    XCTAssertEqual(Growth(0.2).stem, 0)
    XCTAssertEqual(Growth(0.55).bud, 0)
    XCTAssertEqual(Growth(0.8).flush, 0)
    XCTAssertFalse(Growth(1.nextDown).mature)
    XCTAssertTrue(Growth(1).mature)
  }

  func testGoalIconGrowth() throws {
    for species in Species.allCases {
      for seed: UInt64 in [17, 63, 241] {
        var extent = 0
        for progress in [0, 0.2, 0.45, 0.7, 0.99, 1] {
          let plant = Plant(id: seed, species: species, growth: progress)
          let side = Int((96 * (0.6 + 0.1 * Double(species.form.rawValue))).rounded())
          let image = try render(plant, side: side)
          let opaque = (0..<(side * side)).filter { image[$0 * 4 + 3] > 96 }
          let xs = opaque.map { $0 % side }
          let ys = opaque.map { $0 / side }
          let width = try XCTUnwrap(xs.max()) - XCTUnwrap(xs.min())
          let height = try XCTUnwrap(ys.max()) - XCTUnwrap(ys.min())
          let message = "\(species), seed \(seed), progress \(progress)"
          XCTAssertGreaterThan(max(width, height), extent, message)
          XCTAssertLessThan(max(width, height), side - 1, message)
          extent = max(width, height)
          if progress == 1 {
            var closed = plant
            closed.growth = 1.nextDown
            XCTAssertNotEqual(try render(closed, side: side), image, message)
            XCTAssertEqual(try render(plant, side: side), image, message)
          }
        }
      }
    }
  }

  private func render(_ plant: Plant, side: Int) throws -> [UInt8] {
    let context = try XCTUnwrap(CGContext(
      data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.translateBy(x: 0, y: CGFloat(side))
    context.scaleBy(x: 1, y: -1)
    PlantIcon(plant).draw(in: context, size: CGSize(width: side, height: side))
    let pixels = try XCTUnwrap(context.data?.assumingMemoryBound(to: UInt8.self))
    return Array(UnsafeBufferPointer(start: pixels, count: side * side * 4))
  }
}
