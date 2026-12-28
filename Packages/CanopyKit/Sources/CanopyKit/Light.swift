import CoreGraphics
import Foundation

struct Light {
  let hour: Double
  let lunarPhase: LunarPhase?
  init(_ date: Date, calendar: Calendar = .autoupdatingCurrent) {
    lunarPhase = LunarPhase(date)
    let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
    hour =
      Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
  }
  init(hour: Double) {
    self.hour = hour
    // Hour-only Studio samples historically show a full moon.
    lunarPhase = nil
  }

  var night: Double { clamp((abs(hour - 12) - 5.25) / 1.75) }
  var warmth: Double { clamp(1 - abs(abs(hour - 12) - 6) / 1.5) }
  var moonVisible: Bool { -arc > 0.04 }
  var arc: Double { sin((hour - 6) * .pi / 12) }

  func tint(_ day: Int, _ dawn: Int, _ dusk: Int, _ dark: Int) -> Int {
    let warm = hour < 12 ? dawn : dusk
    var color = 0
    for shift in [16, 8, 0] {
      func channel(_ value: Int) -> Double { Double((value >> shift) & 255) }
      let base = channel(day) * (1 - night) + channel(dark) * night
      color |= Int((base * (1 - warmth) + channel(warm) * warmth).rounded()) << shift
    }
    return color
  }
}

extension Art {
  func sky(_ site: Site, _ light: Light, _ time: Double) {
    let w = site.width
    let h = site.ground(0)
    let u = min(w, site.height) / 500
    let top = light.tint(
      site.habitat == .woodland ? 0x86bcb8 : 0x89cddd, 0x907fae, 0x64488b, 0x0a1536)
    let bottom = light.tint(0xffedbe, 0xffda91, 0xff994f, 0x47618c)
    wash(0, h * 0.68, top, bottom)
    wash(h * 0.68, h, bottom, bottom)
    var stars = Dice(seed: site.seed &+ 427)
    for _ in 0..<65 {
      let x = stars.unit() * w
      let y = stars.unit() * h * 0.7
      let r = (0.6 + stars.unit()) * u
      oval(x, y, r, r, 0xfff8db, light.night * (0.74 + 0.24 * sin(time * 1.4 + x)))
    }
    for moon in [false, true] {
      let phase = moon ? (light.hour + 12).truncatingRemainder(dividingBy: 24) : light.hour
      let altitude = moon ? -light.arc : light.arc
      guard moon ? light.moonVisible : altitude > -0.18 else { continue }
      let x = w * (0.5 + (phase - 12) * 0.058)
      // Clear the central ridge at midnight while keeping the sun on its original arc.
      let y = h * (0.575 - (moon ? 0.22 : 0.155) * altitude)
      let r = (moon ? 16 : 27) * u
      let color = moon ? 0xe2edff : 0xfff4b8
      let opacity = clamp(altitude * 5 + (moon ? -0.2 : 0.9))
      let lunar = moon ? light.lunarPhase : nil
      let glow = opacity * (lunar?.illuminated ?? 1)
      if r > 0,
        let halo = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(),
          colors: [rgb(color, 0.38 * glow), rgb(color, 0)] as CFArray, locations: nil)
      {
        c.drawRadialGradient(
          halo, startCenter: pt(x, y), startRadius: r, endCenter: pt(x, y),
          endRadius: r * 2.8, options: [])
      }
      if let lunar {
        oval(x, y, r, r, 0x152445, opacity)
        c.saveGState()
        c.translateBy(x: x, y: y)
        c.addPath(lunar.litPath(radius: r))
        c.setFillColor(rgb(color, opacity))
        c.fillPath()
        c.restoreGState()
      } else {
        oval(x, y, r, r, color, opacity)
      }
    }
    var clouds = Dice(seed: site.seed)
    for _ in 0..<9 {
      let span = w + 200 * u
      let x =
        (span * clouds.unit() + time * (2 + clouds.unit() * 3) * u)
        .truncatingRemainder(dividingBy: span) - 100 * u
      let y = h * (0.32 + clouds.jitter(0.23))
      for _ in 0..<6 {
        oval(
          x + clouds.jitter(54 * u), y + clouds.jitter(6 * u), 36 * u, 5 * u,
          light.tint(0xfffce7, 0xffcbb6, 0xffae83, 0xaabdda), 0.27 - 0.2 * light.night)
      }
    }
  }

  func roots(_ q: Site.Placement, in plan: ScenePlan) {
    c.saveGState()
    defer { c.restoreGState() }
    plan.site.clipToSoil(c, approaches: plan.approaches)
    var d = Dice(seed: q.plant.id &+ 57)
    let r = q.radius * (0.5 + 0.5 * q.plant.growth)
    for _ in 0..<28 {
      let x = q.x + d.jitter(r * 0.7)
      let y = q.y + r * (0.045 + d.jitter(0.055))
      let z = r * (0.05 + d.unit() * 0.09)
      fill(
        [
          pt(x - z * 0.4, y), pt(x - z, y - z), pt(x, y - z * 0.35), pt(x + z * 0.6, y - z),
          pt(x + z * 0.3, y),
        ],
        d.unit() < 0.5 ? 0x315f42 : 0x779949, 0.8)
    }
  }
}

extension Art {
  func fireflies(_ plan: ScenePlan, _ frame: MotionFrame) {
    guard frame.light.night > 0 else { return }
    for item in plan.lights {
      let glow = frame.glow(item)
      guard glow.opacity > 0.001 else { continue }
      for r in [6.0, 3, 1.3] {
        oval(
          glow.x, glow.y, r * item.scale, r * item.scale, 0xfff8a3,
          glow.opacity * (r < 2 ? 1 : 0.15))
      }
    }
  }
}

extension Art {
  func atmosphere(_ plan: ScenePlan, _ frame: MotionFrame) {
    let light = frame.light
    let horizon = plan.site.ground(0)
    if light.night > 0,
      let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [rgb(0x0c133b, 0), rgb(0x0c133b, light.night * light.night * 0.69)] as CFArray,
        locations: nil)
    {
      c.drawLinearGradient(
        gradient, start: pt(0, horizon * 0.45), end: pt(0, horizon * 0.84),
        options: .drawsAfterEndLocation)
    }
    if light.warmth > 0 {
      c.setFillColor(rgb(0xff9500, light.warmth * 0.12))
      c.fill(CGRect(origin: .zero, size: plan.size))
    }
    fireflies(plan, frame)
  }
}
