import CoreGraphics
import Foundation
import SwiftUI

/// Active elapsed time is independent of local clock changes and display cadence.
struct MotionClock {
  private var accrued = 0.0
  private var start: Double?
  mutating func running(_ active: Bool, at now: Double) {
    if active == (start != nil) { return }
    accrued = elapsed(at: now)
    start = active ? now : nil
  }
  func elapsed(at now: Double) -> Double { accrued + max(0, now - (start ?? now)) }
}

private func ease(_ t: Double) -> Double {
  let x = clamp(t)
  return x * x * (3 - 2 * x)
}

/// One sample for the whole scene. A nil time is an intentional still pose.
struct MotionFrame {
  let time: Double?
  let light: Light
  let phase: Double
  let economical: Bool

  init(_ site: Site, time: Double?, light: Light, economical: Bool = false) {
    self.time = time.flatMap { $0.isFinite ? max(0, $0) : nil }
    self.light = light
    phase = site.phase
    self.economical = economical
  }

  struct Pose: Equatable {
    let x, y, flap, opacity: Double
  }

  // One seeded pass in each 18–24 second interval. Butterflies rest during it.
  private var cycle: Double {
    let period = 21 + 3 * sin(phase)
    return ((time ?? 0) + 3 * phase).truncatingRemainder(dividingBy: period)
  }

  func pose(_ a: ScenePlan.Accent, hasBird: Bool) -> Pose {
    let u = a.scale
    let t = time ?? 0
    let day = 1 - light.night
    switch a.kind {
    case .birds:
      let f = time == nil ? 0.5 : cycle / 3.3
      let progress = cos(phase) < 0 ? 1 - clamp(f) : clamp(f)
      let span = a.bounds.width - 18 * u
      let beat = sin(16 * t) * (1 - ease((f - 0.32) / 0.16))
      return Pose(
        x: a.bounds.midX + (progress - 0.5) * span,
        y: a.y - 4 * u * sin(.pi * clamp(f)), flap: beat - 0.24,
        opacity: day * ease(f * 6) * ease((1 - f) * 6))
    case .dragonflies:
      let v = (t + phase).truncatingRemainder(dividingBy: 7.9)
      let dart = ease((v - 1.8) / 0.58) - ease((v - 5.4) / 0.68)
      let dx = time == nil ? 0 : 2 * dart - 1
      return Pose(
        x: a.x + 11 * u * dx, y: a.y + u * (1.6 * sin(2 * t) - 2 * dx),
        flap: economical ? 0 : 0.5 * sin(16 * t), opacity: day)
    default:
      // Stay at the known flower between excursions. End the last excursion
      // before the clock wraps so there is no jump at the next bird pass.
      let start = hasBird ? 3.8 : 0.0
      let v = max(0, cycle - start)
      let f = v.truncatingRemainder(dividingBy: 7)
      let lift = time == nil || v >= 14 ? 0 : ease(f / 1.65) - ease((f - 3.4) / 1.75)
      let flutter = sin(.pi * lift)
      let drift = a.landing == nil ? sin(t * 2.1) : 0
      return Pose(
        x: a.x + ((lift - 0.5) * 22 + drift) * u,
        y: a.y + (3 - 7 * flutter - 2 * lift + drift * 0.65) * u,
        flap: flutter * (0.25 + 0.75 * sin(t * (economical ? 8 : 14))) - (1 - flutter)
          * (a.landing == nil ? 0.4 * sin(t * 8) : 0.72),
        opacity: day)
    }
  }

  func glow(_ a: ScenePlan.Accent) -> Pose {
    let t = time ?? 0
    let ph = Double(a.ordinal) * 3.7 + phase
    let v = (t + phase + 13 - a.delay).truncatingRemainder(dividingBy: 13)
    let pulse = time == nil ? (a.delay < 2.6 ? 0.72 : 0) : pow(sin(.pi * min(v / 1.55, 1)), 2)
    return Pose(
      x: a.x + a.scale * 9 * sin(t * 0.61 + ph),
      y: a.y + a.scale * 5 * cos(t * 0.86 + ph), flap: 0,
      opacity: light.night * (v >= 1.55 && time != nil ? 0 : pulse))
  }

  /// Both bands meet at exactly the same x coordinate. The lower trunk and
  /// its shadow are stationary. Short stems hinge at ground level instead.
  func pivot(_ q: Site.Placement) -> Double {
    guard q.plant.tier >= 3 else { return q.y }
    return max(0, (q.y - q.height * 0.23 * q.plant.growth).rounded())
  }

  func transform(_ q: Site.Placement) -> CGAffineTransform {
    let shear = bend(q)
    return CGAffineTransform(a: 1, b: 0, c: shear, d: 1, tx: -shear * pivot(q), ty: 0)
  }

  func bend(_ q: Site.Placement) -> Double {
    guard let time else { return 0 }
    return q.wind(time + phase, flutter: !economical)
  }
}

extension Site.Placement {
  // Stay within the existing mature wind margins in Layout and Art.tree.
  func wind(_ time: Double, flutter: Bool = true) -> Double {
    let response: Double
    switch plant.species.form {
    case .groundcover: response = 0.064
    case .perennial: response = 0.067
    case .shrub: response = 0.026
    case .understory: response = 0.022
    case .canopy: response = 0.016
    }
    let local = time - x / 115 - depth * 0.35
    let pulse = pow(0.5 - 0.5 * cos(local * 0.64 + 0.4 * sin(local * 0.32)), 3)
    let detail = flutter ? 0.09 * sin(3.1 * local + Double(plant.id % 997)) : 0
    return response * ((0.11 + 0.8 * pulse) * sin(1.55 * local) + detail)
  }
}

/// Studio can freeze the same sample across multiple viewport sizes.
public struct GardenMoment: Equatable, Sendable {
  public let seconds: Double
  public let hour: Double
  public init(seconds: Double, hour: Double = 12) {
    self.seconds = seconds.isFinite ? max(0, seconds) : 0
    self.hour = hour.isFinite ? min(24, max(0, hour)) : 12
  }
}

struct MotionTimeline<Content: View>: View {
  let site: Site
  let selected: Bool
  let moment: GardenMoment?
  @ViewBuilder let content: (MotionFrame) -> Content
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  @State private var clock = MotionClock()
  @State private var economical = ProcessInfo.processInfo.isLowPowerModeEnabled
  private var now: Double { ProcessInfo.processInfo.systemUptime }

  var body: some View {
    let visible = selected && phase == .active && moment == nil
    let moving = visible && !reduced
    TimelineView(
      .animation(minimumInterval: reduced ? 60 : 1.0 / (economical ? 8 : 15), paused: !visible)
    ) { tick in
      let light = moment.map { Light(hour: $0.hour) } ?? Light(tick.date)
      let seconds = moment?.seconds ?? (reduced ? nil : clock.elapsed(at: now))
      content(
        MotionFrame(site, time: seconds, light: light, economical: moment == nil && economical))
    }
    .onAppear {
      economical = ProcessInfo.processInfo.isLowPowerModeEnabled
      clock.running(moving, at: now)
    }
    .onDisappear { clock.running(false, at: now) }
    .onChange(of: moving) { clock.running($0, at: now) }
    .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
      economical = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
  }
}
