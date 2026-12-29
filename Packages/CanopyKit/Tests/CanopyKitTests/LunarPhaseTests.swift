import XCTest

@testable import CanopyKit

final class LunarPhaseTests: XCTestCase {
  private func date(_ stamp: String) -> Date {
    ISO8601DateFormatter().date(from: stamp)!
  }

  func testPrimaryPhases() {
    // US Naval Observatory, Universal Time
    // https://aa.usno.navy.mil/calculated/moon/phases?year=2026&submit=Get+Data
    let samples = [
      ("2026-01-18T19:52:00Z", "New moon", 0.0),
      ("2026-01-26T04:47:00Z", "First quarter", 0.5),
      ("2026-02-01T22:09:00Z", "Full moon", 1.0),
      ("2026-02-09T12:43:00Z", "Last quarter", 0.5),
      ("2026-12-09T00:52:00Z", "New moon", 0.0),
      ("2026-12-17T05:42:00Z", "First quarter", 0.5),
      ("2026-12-24T01:28:00Z", "Full moon", 1.0),
      ("2026-12-30T18:59:00Z", "Last quarter", 0.5),
    ]
    for (stamp, name, fraction) in samples {
      let phase = LunarPhase(date(stamp))
      XCTAssertEqual(phase.name(GuideLanguage(Locale(identifier: "en"))), name)
      XCTAssertEqual(phase.illuminated, fraction, accuracy: 0.01, stamp)
      let path = phase.litPath(radius: 1)
      XCTAssertEqual(
        path.contains(CGPoint(x: 0.5, y: 0)), name == "First quarter" || name == "Full moon")
      XCTAssertEqual(
        path.contains(CGPoint(x: -0.5, y: 0)), name == "Last quarter" || name == "Full moon")
    }
  }

  func testCrescentsAndGibbous() {
    let spanish = GuideLanguage(Locale(identifier: "es_MX"))
    for (stamp, name, waxing, gibbous) in [
      ("2026-12-13T00:00:00Z", "Luna creciente", true, false),
      ("2026-12-20T00:00:00Z", "Luna gibosa creciente", true, true),
      ("2026-12-27T00:00:00Z", "Luna gibosa menguante", false, true),
      ("2027-01-03T00:00:00Z", "Luna menguante", false, false),
    ] {
      let phase = LunarPhase(date(stamp))
      XCTAssertEqual(phase.name(spanish), name)
      XCTAssertEqual(phase.waxing, waxing)
      let path = phase.litPath(radius: 1)
      XCTAssertEqual(path.contains(.zero), gibbous)
      XCTAssertEqual(path.contains(CGPoint(x: 0.95, y: 0)), waxing)
      XCTAssertEqual(path.contains(CGPoint(x: -0.95, y: 0)), !waxing)
    }
  }

  func testDirectionReversesAcrossNewAndFullMoon() {
    for (stamp, waxingAfter) in [
      ("2026-12-09T00:52:00Z", true), ("2026-12-24T01:28:00Z", false),
    ] {
      let instant = date(stamp)
      let before = LunarPhase(instant.addingTimeInterval(-6 * 3600))
      let after = LunarPhase(instant.addingTimeInterval(6 * 3600))
      XCTAssertEqual(before.waxing, !waxingAfter)
      XCTAssertEqual(after.waxing, waxingAfter)
      XCTAssertEqual(before.illuminated, after.illuminated, accuracy: 0.002)
    }
  }

  func testLocalMidnightDoesNotResetPhase() throws {
    var west = Calendar(identifier: .gregorian)
    west.timeZone = TimeZone(secondsFromGMT: -6 * 3600)!
    var east = west
    east.timeZone = TimeZone(secondsFromGMT: 9 * 3600)!
    let midnight = date("2027-01-01T06:00:00Z")
    let before = Light(midnight.addingTimeInterval(-60), calendar: west)
    let after = Light(midnight, calendar: west)
    XCTAssertGreaterThan(before.hour, 23)
    XCTAssertEqual(after.hour, 0)
    let a = try XCTUnwrap(before.lunarPhase).illuminated
    let b = try XCTUnwrap(after.lunarPhase).illuminated
    XCTAssertGreaterThan(a, b)
    XCTAssertLessThan(a - b, 0.001)
    let sameInstant = Light(midnight, calendar: east)
    XCTAssertEqual(sameInstant.hour, 15)
    XCTAssertEqual(try XCTUnwrap(sameInstant.lunarPhase).illuminated, b)
  }
}
