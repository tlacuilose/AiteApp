#if os(iOS)
import CoreMotion
#endif
import SwiftUI

// A driven, damped oscillator for each standing wave in a shallow rectangular tank.
struct WaterMotion: Equatable {
    struct Mode: Equatable {
        var displacement = 0.0
        var velocity = 0.0

        mutating func advance(target: Double, frequency: Double, damping: Double, dt: Double) {
            velocity += ((target - displacement) * frequency * frequency - damping * velocity) * dt
            displacement += velocity * dt
        }
    }

    // A crest and its trailing trough travel away from the impact wall.
    // Mirror the pulse at the far wall so it returns without flipping sign.
    struct Rebound: Equatable {
        let fromRight: Bool
        let strength: Double
        var age = 0.0

        func height(x: Double, progress: Double) -> Double {
            let distance = fromRight ? 1 - x : x
            let travel = age * (0.68 + 1.75 * sqrt(progress))
            func pulse(_ offset: Double) -> Double {
                let u = offset / (0.072 + 0.038 * age)
                guard abs(u) < 4 else { return 0 }
                return (1 - u * u) * exp(-0.5 * u * u)
            }
            let envelope = min(1, age * 22) * exp(-1.75 * age)
            return 0.13 * strength * envelope * (pulse(distance - travel)
                + pulse(distance + travel) + 0.72 * pulse(2 - distance - travel))
        }
    }

    // A square is unchanged by a quarter turn. Solve against the nearest wall
    // so the local slope stays finite even when the phone is exactly sideways.
    var wallAngle: Double {
        (inclination.displacement / (.pi / 2)).rounded() * (.pi / 2)
    }

    // Ease wall-specific details out over the last 20° before the axes swap.
    var wallDetailOpacity: Double {
        let distance = .pi / 4 - abs(inclination.displacement - wallAngle)
        let t = min(1, max(0, distance / (.pi / 9)))
        return t * t * (3 - 2 * t)
    }

    private var peakSpeed = 0.0
    private var emittedThisSwing = false
    private(set) var rebounds: [Rebound] = []
    // Air follows a slower current than the free surface.
    var current = Mode()
    var inclination = Mode()
    var tilt = Mode()
    var surge = Mode()
    var ripple = Mode()

    mutating func advance(gravity: Double, gravityY: Double = -1, lateral: Double, vertical: Double, elapsed: Double) {
        // Ignore drift near level and limit sharp impulses before driving the spring.
        let lean = copysign(max(0, abs(gravity) - 0.015), gravity)
        let impulse = tanh(1.7 * lateral)
        // Work in device axes. Unwrap across inversion, and retain the last
        // down direction when a face-up phone has no useful in-plane gravity.
        let previous = inclination.displacement
        var angle = previous
        if hypot(gravity, gravityY) > 0.08 {
            let delta = atan2(gravity, -gravityY) - previous
            angle += atan2(sin(delta), cos(delta))
        }
        let target = tanh(1.65 * lean + 0.85 * impulse)
        // A new acceleration sample cannot describe a whole delivery gap.
        let dt = min(0.05, max(0, elapsed))
        let steps = max(1, Int((dt * 120).rounded()))
        for _ in 0..<steps {
            let step = dt / Double(steps)
            inclination.advance(target: angle, frequency: 22, damping: 42, dt: step)
            tilt.advance(target: target, frequency: 12, damping: 13.5, dt: step)
            for i in rebounds.indices { rebounds[i].age += step }
            rebounds.removeAll { $0.age > 1.9 }
            // Release a wave as the rush into a corner slows. A held tilt
            // and sensor noise should never generate repeated impacts.
            let speed = tilt.velocity
            if speed * peakSpeed <= 0 {
                peakSpeed = 0
                emittedThisSwing = false
            }
            if abs(speed) > abs(peakSpeed) {
                peakSpeed = speed
            } else if !emittedThisSwing && abs(peakSpeed) > 3.1 && speed / peakSpeed < 0.55 {
                if rebounds.last.map({ $0.age > 0.28 }) ?? true {
                    let strength = min(1, (abs(peakSpeed) - 3.1) / 5)
                    rebounds.append(Rebound(fromRight: peakSpeed > 0, strength: strength))
                }
                emittedThisSwing = true
            }
            current.advance(target: tilt.displacement, frequency: 5, damping: 9, dt: step)
            surge.advance(target: tanh(vertical), frequency: 18, damping: 19, dt: step)
            ripple.advance(target: tanh(impulse + tilt.velocity * 0.07), frequency: 21, damping: 22, dt: step)
        }
    }

    // Solve for the waterline after clipping at the floor and ceiling.
    // Heights are normalized, with zero at the floor.
    func heights(progress: Double, size: CGSize, cornerRadius: Double = 0) -> [Double] {
        let n = 96
        let aspect = size.width / max(1, size.height)
        let slope = aspect * tan(inclination.displacement - wallAngle)
        // Blend out wall-specific ripples where the local axes exchange places.
        let waveScale = abs(cos(2 * inclination.displacement))
        var heights = (0...n).map { i -> Double in
            let x = Double(i) / Double(n)
            let edge = min(x, 1 - x) * size.width
            let meniscus = 2.6 * exp(-edge / 4.2) / max(size.height, 1)
            let depth = 1.3 - 0.7 * progress
            let wave = 0.032 * surge.displacement * cos(2 * .pi * x)
                - 0.021 * ripple.displacement * cos(3 * .pi * x)
            let roll = 0.032 * tanh(tilt.velocity / 6) * cos(.pi * x)
            let echo = rebounds.reduce(0.0) { $0 + $1.height(x: x, progress: progress) }
            return progress + slope * (x - 0.5) + waveScale * (0.30 * echo + depth * (wave + roll) + meniscus)
        }
        // At the rounded ends each column loses the same arc at top and bottom.
        // Integrate only the visible area, including for very shallow fills.
        let insets = (0...n).map { i -> Double in
            let edge = Double(min(i, n - i)) * size.width / Double(n)
            guard edge < cornerRadius else { return 0 }
            return (cornerRadius - sqrt(edge * (2 * cornerRadius - edge))) / size.height
        }
        let capacity = Double(n) - 2 * insets.reduce(0, +) + insets[0] + insets[n]
        let limit = 2 + abs(slope) / 2
        var low = -limit, high = limit, shift = 0.0
        for _ in 0..<22 {
            var volume = 0.0
            var free = 0.0
            for i in heights.indices {
                let weight = i == 0 || i == n ? 0.5 : 1.0
                let inset = insets[i]
                volume += (min(1 - inset, max(inset, heights[i])) - inset) * weight
                if heights[i] > inset && heights[i] < 1 - inset { free += weight }
            }
            let error = progress * capacity - volume
            if abs(error) < 0.00001 { break }
            if error > 0 { low = shift } else { high = shift }
            let next = shift + error / max(1, free)
            let offset = (next > low && next < high ? next : (low + high) / 2) - shift
            shift += offset
            for i in heights.indices { heights[i] += offset }
        }
        return heights
    }
}

struct WaterFrames {
    private var motion = WaterMotion()
    private var lastTime: Double?

    mutating func advance(at time: Double, gravity: Double, gravityY: Double,
                          lateral: Double, vertical: Double) -> WaterMotion {
        let elapsed = time - (lastTime ?? time)
        lastTime = time
        motion.advance(gravity: gravity, gravityY: gravityY, lateral: lateral, vertical: vertical, elapsed: elapsed)
        return motion
    }
}

#if os(iOS)
@MainActor @Observable
final class WaterSensor {
    static let shared = WaterSensor(manager: CMMotionManager())
    private let manager: CMMotionManager
    private var users = 0
    private var frames = WaterFrames()
    private var displayLink: CADisplayLink?
    private(set) var surface = WaterMotion()
    private(set) var displayRotation = 0.0

    init(manager: CMMotionManager) {
        self.manager = manager
    }

    func start() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1 / 60
        manager.startDeviceMotionUpdates()
        let link = CADisplayLink(target: self, selector: #selector(drawFrame(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    // Sensor callbacks may arrive twice between frames or skip a refresh.
    // Sample the latest input once per frame and advance on the display clock.
    @objc private func drawFrame(_ link: CADisplayLink) {
        guard let sample = manager.deviceMotion else { return }
        let orientation = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }?.interfaceOrientation
        // Only the drawing compensates for a rotated window. Never feed
        // a change of interface orientation into the motion integrator.
        let rotation: Double
        switch orientation {
        case .landscapeLeft: rotation = .pi / 2
        case .landscapeRight: rotation = -.pi / 2
        case .portraitUpsideDown: rotation = .pi
        case .portrait: rotation = 0
        default: rotation = displayRotation
        }
        if rotation != displayRotation { displayRotation = rotation }
        let state = frames.advance(at: link.targetTimestamp,
                                   gravity: sample.gravity.x, gravityY: sample.gravity.y,
                                   lateral: sample.userAcceleration.x, vertical: sample.userAcceleration.y)
        let change = abs(surface.inclination.displacement - state.inclination.displacement)
            + abs(surface.tilt.displacement - state.tilt.displacement)
            + abs(surface.surge.displacement - state.surge.displacement)
            + abs(surface.ripple.displacement - state.ripple.displacement)
            + abs(surface.current.displacement - state.current.displacement)
        if change > 0.004 || !state.rebounds.isEmpty || !surface.rebounds.isEmpty { surface = state }
    }

    func stop() {
        users -= 1
        if users == 0 {
            displayLink?.invalidate()
            displayLink = nil
            manager.stopDeviceMotionUpdates()
            frames = WaterFrames()
            surface = WaterMotion()
        }
    }
}

#endif

struct GoalWater: View {
    static let preferenceKey = "goalWaterEnabled"
    static let enabledByDefault = true

    let progress: Double
    let tint: Color
    let achieved: Bool
    let id: UUID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated static let cornerRadius = 11.0

    func shouldAnimate(phase: ScenePhase, reduceMotion: Bool) -> Bool {
        !reduceMotion && phase == .active && progress > 0 && (progress < 1 || achieved)
    }

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .circular)
        ZStack {
            Color.clear
            if shouldAnimate(phase: phase, reduceMotion: reduceMotion) {
                animatedWater
                    #if os(iOS)
                    .rotationEffect(.radians(WaterSensor.shared.displayRotation - WaterSensor.shared.surface.wallAngle))
                    .transaction { $0.animation = nil }
                    .onAppear { WaterSensor.shared.start() }
                    .onDisappear { WaterSensor.shared.stop() }
                    #endif
            } else if progress > 0 {
                water(WaterMotion())
            }
        }
        .overlay {
            LinearGradient(
                colors: [.white.opacity(0.16), .white.opacity(0.025), .clear, .white.opacity(0.08)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        .clipShape(tile)
        .overlay {
            if reduceTransparency || contrast == .increased {
                tile.strokeBorder(.primary.opacity(0.55), lineWidth: 1.25)
            } else {
                tile.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.62), tint.opacity(0.38), .black.opacity(0.23)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 0.85
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var animatedWater: some View {
        #if os(iOS)
        let motion = WaterSensor.shared.surface
        #else
        let motion = WaterMotion()
        #endif
        if achieved {
            TimelineView(.animation(minimumInterval: 1 / 24)) { frame in
                water(motion, time: frame.date.timeIntervalSinceReferenceDate)
            }
        } else {
            water(motion)
        }
    }

    private func water(_ motion: WaterMotion, time: Double? = nil) -> some View {
        let dark = scheme == .dark
        return Canvas { context, size in
            let w = size.width, h = size.height
            guard w > 0, h > 0 else { return }
            // Keep the depth gradient aligned with gravity as the supporting wall changes.
            let angle = motion.inclination.displacement - motion.wallAngle
            let dx = sin(angle), dy = cos(angle)
            let span = abs(dx) * w + abs(dy) * h
            let bottom = CGPoint(x: (w + dx * span) / 2, y: (h + dy * span) / 2)
            let top = CGPoint(x: bottom.x - dx * span * progress, y: bottom.y - dy * span * progress)
            let shading = GraphicsContext.Shading.linearGradient(Gradient(colors: [
                tint.opacity(dark ? 0.32 : 0.25), tint.opacity(dark ? 0.55 : 0.48)
            ]), startPoint: top, endPoint: bottom)
            if progress >= 1 {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: shading)
                if let time {
                    // Counter-rotate the drawing axes so bubbles always rise against gravity.
                    var air = context
                    air.translateBy(x: w / 2, y: h / 2)
                    air.rotate(by: .radians(-angle))
                    air.translateBy(x: -w / 2, y: -h / 2)
                    drawBubbles(in: air, size: size, time: time, motion: motion)
                }
                return
            }
            let levels = motion.heights(progress: progress, size: size, cornerRadius: Self.cornerRadius)
            let points = levels.enumerated().map { i, level in
                CGPoint(x: w * Double(i) / Double(levels.count - 1), y: h * (1 - level))
            }
            var line = Path()
            line.addLines(points)
            var pool = line
            pool.addLine(to: CGPoint(x: w, y: h))
            pool.addLine(to: CGPoint(x: 0, y: h))
            pool.closeSubpath()
            context.fill(pool, with: shading)
            context.clip(to: pool)
            // The glint follows the tangent to the water, independent of the wall.
            let reflection = GraphicsContext.Shading.linearGradient(Gradient(stops: [
                .init(color: .white.opacity(0.64), location: 0),
                .init(color: .white.opacity(0.09), location: 0.21),
                .init(color: .white.opacity(0.05), location: 0.61),
                .init(color: .white.opacity(0.56), location: 0.86),
                .init(color: .white.opacity(0.25), location: 1)
            ]), startPoint: CGPoint(x: (w - dy * span) / 2, y: (h + dx * span) / 2),
                endPoint: CGPoint(x: (w + dy * span) / 2, y: (h - dx * span) / 2))
            context.stroke(line, with: reflection, lineWidth: 2.4)
            let detail = motion.wallDetailOpacity
            // A hard impact traps a few air pockets below the active corner.
            // Clip them to the actual moving surface as the crest recedes.
            for hit in motion.rebounds where hit.strength > 0.6 && hit.age < 0.85 {
                for i in 0..<3 {
                    let k = Double(i)
                    let life = (hit.age - k * 0.025) / (0.48 + 0.04 * k)
                    guard life > 0, life < 1 else { continue }
                    let distance = 5 + k * 6 + life * (22 + 16 * sin(k * 9))
                    let x = hit.fromRight ? w - distance : distance
                    let column = Int(min(1, max(0, x / w)) * Double(points.count - 1))
                    let surface = max(0, points[column].y)
                    let depth = (0.14 + 0.04 * k) * h * (1 - life)
                    let radius = 0.85 + 0.33 * k
                    bubble(in: context, x: x, y: surface + depth, rx: radius, ry: radius,
                           opacity: detail * 0.72 * hit.strength * sin(.pi * life))
                }
            }
            // The curved lip catches light. Keep it inside the pool.
            let phase = 1.8 * motion.tilt.displacement + motion.surge.displacement + progress * 17
            var inner = Path()
            inner.addLines(points.map { point in
                let x = point.x / w
                let depth = 2.5 + 1.1 * sin(x * 12 + phase) + 0.65 * sin(x * 26 - phase)
                return CGPoint(x: point.x, y: point.y + depth * min(1, max(0, point.y / 4)))
            })
            var lip = inner
            lip.addLine(to: CGPoint(x: w, y: -h * 2))
            lip.addLine(to: CGPoint(x: 0, y: -h * 2))
            lip.closeSubpath()
            context.fill(lip, with: .color(tint.opacity(0.22 * detail)))
            context.stroke(inner, with: .color(.black.opacity(0.10 * detail)), lineWidth: 0.7)

            // Focus light into broken, tapered patches. Fade at the ceiling
            // so the reflection disappears where the tank is completely full.
            for band in 0..<2 {
                let k = Double(band)
                var upper = [CGPoint]()
                var lower = [CGPoint]()
                for (point, level) in zip(points, levels) {
                    let x = point.x / w
                    let a = sin(x * 15 + k * 2 + phase)
                    let b = cos(x * 32 - phase + k)
                    let depth = max(0, min(1, (1 - level) * h / 6))
                    let y = point.y + 8 + k * 7 + a * 3 + b * 1.5
                    let radius = max(0, a - b + 0.3) * depth * 1.6
                    upper.append(CGPoint(x: point.x, y: y - radius))
                    lower.append(CGPoint(x: point.x, y: y + radius))
                }
                var patch = Path()
                patch.addLines(upper + lower.reversed())
                patch.closeSubpath()
                var light = context
                light.opacity = detail * (0.24 - k * 0.11)
                light.fill(patch, with: reflection)
            }
        }
    }

    // Deterministic particle paths keep each goal's streams stable through
    // list reuse. Larger bubbles rise faster and flatten near the top.
    private func drawBubbles(in context: GraphicsContext, size: CGSize, time: Double, motion: WaterMotion) {
        let seed = Double(id.uuid.0) / 255
        let lean = motion.current.displacement
        let streams = [0.14, 0.74, 0.88]
        for (i, stream) in streams.enumerated() {
            let index = Double(i)
            let phase = seed + index * 0.618
            let radius = 0.85 + 1.2 * pow(sin(phase * 12.7), 2)
            let period = 6.4 - 0.8 * radius
            let life = (time / period + phase).truncatingRemainder(dividingBy: 1) / 0.72
            guard life < 1 else { continue }
            let rise = life * (0.72 + 0.28 * life)
            let sway = sin(life * 7 + phase * 23) * 2.2
            let origin = stream * size.width + 7 * sin(phase * 53)
            let drift = lean * rise * size.height * (0.095 + radius * 0.041)
            let x = min(size.width - radius, max(radius, origin + sway - drift))
            let y = max(radius, size.height * (1 - rise))
            let flatten = max(0, (life - 0.96) / 0.04)
            let rx = radius * (1 + flatten * 0.45)
            let ry = radius * (1 - flatten * 0.55)
            let fade = min(1, life * 9, (1 - life) * 28)
            bubble(in: context, x: x, y: y, rx: rx, ry: ry, opacity: fade * 0.82)
        }
    }

    private func bubble(in context: GraphicsContext, x: Double, y: Double,
                        rx: Double, ry: Double, opacity: Double) {
        var light = context
        light.opacity = opacity
        let bubble = Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
        light.fill(bubble, with: .linearGradient(Gradient(colors: [
            .white.opacity(0.35), .black.opacity(0.09), .white.opacity(0.17)
        ]), startPoint: CGPoint(x: x, y: y - ry), endPoint: CGPoint(x: x, y: y + ry)))
        light.stroke(bubble, with: .color(.white.opacity(0.43)), lineWidth: 0.55)
        light.fill(Path(ellipseIn: CGRect(x: x - rx * 0.62, y: y - ry * 0.7,
                                          width: rx * 0.65, height: ry * 0.5)),
                   with: .color(.white.opacity(0.9)))
    }
}
