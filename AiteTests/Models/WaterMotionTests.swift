import CoreMotion
import Foundation
import SwiftUI
import Testing
@testable import Aite

struct WaterMotionTests {
    @MainActor @Test func existingWaterPreferencesTakePrecedence() throws {
        let suite = "Aite.WaterTests.\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        func enabled() -> Bool {
            AppStorage(wrappedValue: GoalWater.enabledByDefault, GoalWater.preferenceKey, store: store).wrappedValue
        }
        #expect(enabled())
        for saved in [false, true] {
            store.set(saved, forKey: "goalWaterEnabled")
            #expect(enabled() == saved)
            #expect(store.object(forKey: "goalWaterEnabled") as? Bool == saved)
        }
    }

    @MainActor @Test func waterRespectsReduceMotionAndSceneActivity() {
        for (progress, achieved, animated) in [(0.0, false, false), (0.5, false, true),
                                               (1.0, false, false), (1.0, true, true)] {
            let tile = GoalWater(progress: progress, tint: .blue, achieved: achieved, id: UUID())
            #expect(tile.shouldAnimate(phase: .active, reduceMotion: false) == animated)
            #expect(!tile.shouldAnimate(phase: .active, reduceMotion: true))
            #expect(!tile.shouldAnimate(phase: .inactive, reduceMotion: false))
            #expect(!tile.shouldAnimate(phase: .background, reduceMotion: false))
        }
    }

    private final class MotionManager: CMMotionManager {
        var starts = 0
        var stops = 0
        override var isDeviceMotionAvailable: Bool { true }
        override func startDeviceMotionUpdates() { starts += 1 }
        override func stopDeviceMotionUpdates() { stops += 1 }
    }

    @MainActor @Test func lastWaterTileReleasesDisplayLink() {
        let manager = MotionManager()
        weak var released: WaterSensor?
        autoreleasepool {
            let sensor = WaterSensor(manager: manager)
            released = sensor
            for cycle in 1...3 {
                sensor.start()
                sensor.start()
                sensor.stop()
                #expect(manager.starts == cycle)
                #expect(manager.stops == cycle - 1)
                sensor.stop()
                #expect(manager.stops == cycle)
            }
        }
        // An active CADisplayLink retains its target even after all rows leave.
        #expect(released == nil)
    }

    @Test func conservesVolumeAtWalls() {
        var motion = WaterMotion()
        for i in 0..<100 {
            motion.advance(gravity: i < 50 ? 0.6 : -0.6, lateral: 0.12, vertical: 0.3, elapsed: 1/60)
            for progress in [0.0001, 0.03, 0.32, 0.5, 0.91, 0.9999] {
                let levels = motion.heights(progress: progress, size: CGSize(width: 390, height: 70))
                let clipped = levels.map { max(0, min(1, $0)) }
                let sum = clipped.dropFirst().dropLast().reduce(0, +) + (clipped[0] + clipped.last!) / 2
                #expect(abs(sum / Double(levels.count - 1) - progress) < 0.00001)
            }
        }
    }

    @Test func rollsThenSettlesAfterImpulse() {
        var motion = WaterMotion()
        motion.advance(gravity: 0, lateral: 0.5, vertical: -0.25, elapsed: 0.05)
        #expect(motion.tilt.displacement > 0)
        #expect(motion.surge.displacement < 0)
        var reversed = false
        for _ in 0..<180 {
            motion.advance(gravity: 0, lateral: 0, vertical: 0, elapsed: 1/60)
            if motion.tilt.displacement < -0.01 { reversed = true }
        }
        #expect(reversed)
        #expect(abs(motion.tilt.displacement) < 0.001)
        #expect(abs(motion.surge.displacement) < 0.001)
        #expect(abs(motion.ripple.displacement) < 0.001)
    }
}

extension WaterMotionTests {
    @Test func hardTiltReboundsAndHeldTiltSettles() {
        var motion = WaterMotion()
        for _ in 0..<15 {
            motion.advance(gravity: 0.5, lateral: 0, vertical: 0, elapsed: 1/60)
        }
        #expect(motion.rebounds.first?.fromRight == true)
        #expect(motion.current.displacement < motion.tilt.displacement)
        for _ in 0..<240 {
            motion.advance(gravity: 0.5, lateral: 0, vertical: 0, elapsed: 1/60)
        }
        #expect(motion.rebounds.isEmpty)
        for _ in 0..<15 {
            motion.advance(gravity: 0, lateral: 0, vertical: 0, elapsed: 1/60)
        }
        #expect(motion.rebounds.last?.fromRight == false)
    }

    @Test func waveCrossesTankThenReturns() {
        var wave = WaterMotion.Rebound(fromRight: false, strength: 1, age: 0.21)
        let first = wave.height(x: 0.4, progress: 0.5)
        #expect(first > 0.08)
        #expect(wave.height(x: 0.4, progress: 0.05) < first)
        wave.age = 0.84
        let echo = wave.height(x: 0.4, progress: 0.5)
        #expect(echo > 0.01 && echo < first)
    }

    @Test func smallTremorsDoNotCauseImpacts() {
        var motion = WaterMotion()
        for i in 0..<180 {
            motion.advance(gravity: 0.002 * sin(Double(i)), lateral: 0, vertical: 0, elapsed: 1/60)
            #expect(motion.rebounds.isEmpty)
        }
    }
}

extension WaterMotionTests {
    @Test func deliberateSlowTiltDoesNotSplash() {
        var motion = WaterMotion()
        for i in 0...240 {
            motion.advance(gravity: 0.125 * sin(Double(i) * .pi / 120),
                           lateral: 0, vertical: 0, elapsed: 1/60)
            #expect(motion.rebounds.isEmpty)
        }
    }
}

extension WaterMotionTests {
    @Test func roundedTilePreservesVisibleProgress() {
        let side = 48.0
        let radius = GoalWater.cornerRadius
        let area = side * side - (4 - Double.pi) * radius * radius
        var motion = WaterMotion()
        for frame in 0..<60 {
            for progress in [0.001, 0.05, 0.25, 0.5, 0.86, 0.999] {
                let levels = motion.heights(progress: progress, size: CGSize(width: side, height: side),
                                            cornerRadius: radius)
                // Sample the midpoint of each segment against the circular corners.
                let dx = side / Double(levels.count - 1)
                var filled = 0.0
                for i in 1..<levels.count {
                    let x = (Double(i) - 0.5) * dx
                    let offset = max(0, radius - min(x, side - x))
                    let floor = radius - sqrt(radius * radius - offset * offset)
                    let y = side * (levels[i - 1] + levels[i]) / 2
                    filled += dx * max(0, min(side - floor, y) - floor)
                }
                #expect(abs(filled / area - progress) < 0.002)
            }
            motion.advance(gravity: frame < 30 ? 0.6 : -0.6, lateral: 0.1, vertical: 0.3, elapsed: 1/60)
        }
    }
}

extension WaterMotionTests {
    @Test func crossesInversionAndIgnoresFlatSensorNoise() {
        var motion = WaterMotion()
        for degree in 0...360 {
            let angle = Double(degree) * .pi / 180
            let last = motion.inclination.displacement
            motion.advance(gravity: sin(angle), gravityY: -cos(angle), lateral: 0, vertical: 0, elapsed: 1/60)
            #expect(abs(motion.inclination.displacement - last) < 0.04)
        }
        #expect(motion.inclination.displacement > 6)
        for _ in 0..<120 {
            motion.advance(gravity: 0.01, gravityY: 0.01, lateral: 0, vertical: 0, elapsed: 1/60)
        }
        #expect(abs(motion.inclination.displacement - 2 * .pi) < 0.2)
    }

    @Test func reversalsAndBumpsStayBounded() {
        for rate in [30, 60, 120] {
            var motion = WaterMotion()
            let size = CGSize(width: 48, height: 48)
            var peak = 0.0
            var step = 0.0
            var previous = [Double]()
            for frame in 0..<(rate * 5) {
                let t = Double(frame) / Double(rate)
                let active = t < 2
                let bump = active && t.truncatingRemainder(dividingBy: 0.16) < 0.05
                motion.advance(gravity: active ? sin(8 * t) : 0,
                               lateral: bump ? 1.5 : 0, vertical: bump ? -1.2 : 0,
                               elapsed: frame == rate ? 0.18 : 1 / Double(rate))
                // Measure slosh separately from the intended change in the horizon.
                var waves = motion
                waves.inclination = .init()
                let levels = [0.4, 0.5, 0.6].flatMap { progress in
                    waves.heights(progress: progress, size: size, cornerRadius: GoalWater.cornerRadius)
                        .map { $0 - progress }
                }
                peak = max(peak, levels.map(abs).max()!)
                for (old, new) in zip(previous, levels) { step = max(step, abs(new - old)) }
                previous = levels
            }
            #expect(peak > 0.07 && peak < 0.2)
            #expect(step < 0.09)
            #expect(abs(motion.tilt.displacement) < 0.001)
            #expect(motion.rebounds.isEmpty)
        }
    }
}

extension WaterMotionTests {
    @Test func waterFollowsTheHorizonUpToRotation() {
        for direction in [-1.0, 1.0] {
            var motion = WaterMotion()
            for degrees in [15.0, 30, 45, 60, 75, 89, 90, 91] {
                let angle = direction * degrees * .pi / 180
                for _ in 0..<90 {
                    motion.advance(gravity: sin(angle), gravityY: -cos(angle),
                                   lateral: 0, vertical: 0, elapsed: 1/60)
                }
                let levels = motion.heights(progress: 0.5, size: CGSize(width: 48, height: 48),
                                            cornerRadius: GoalWater.cornerRadius)
                let slope = (levels[72] - levels[24]) * 2
                #expect(abs(motion.wallAngle + atan(slope) - angle) < 0.01)
                if degrees >= 75 {
                    #expect(abs(motion.wallAngle - direction * .pi / 2) < 0.001)
                }
            }
        }
    }
}

extension WaterMotionTests {
    @Test func wallDetailsEaseThroughEveryDiagonal() {
        var motion = WaterMotion()
        for diagonal in [-135.0, -45, 45, 135] {
            func opacity(_ offset: Double) -> Double {
                motion.inclination.displacement = (diagonal + offset) * .pi / 180
                return motion.wallDetailOpacity
            }
            #expect(opacity(0) < 0.0001)
            #expect(opacity(-1) < 0.01 && opacity(1) < 0.01)
            #expect(abs(opacity(-10) - opacity(10)) < 0.0001)
            #expect(abs(opacity(10) - 0.5) < 0.0001)
            #expect(opacity(-21) == 1 && opacity(21) == 1)
        }
    }
}

extension WaterMotionTests {
    @Test func rapidReversalsAdvanceBetweenSensorUpdates() {
        // The same gravity sample can span several display frames. Deliver
        // varying bursts of 60 Hz samples to a 120 Hz display.
        var frames = WaterFrames()
        var previous = 0.0
        var previousStep = 0.0
        var largestChange = 0.0
        var peak = 0.0
        var held = 0
        for i in 0...360 {
            let t = Double(i) / 120
            let sampleTime = Double((i / 6) * 6) / 120
            let angle = Double.pi / 3 * cos(5 * .pi * sampleTime)
            let motion = frames.advance(at: t, gravity: sin(angle), gravityY: -cos(angle),
                                        lateral: 0, vertical: 0)
            let position = motion.inclination.displacement
            let step = position - previous
            if i > 60 {
                if step == 0 { held += 1 }
                largestChange = max(largestChange, abs(step - previousStep))
                peak = max(peak, abs(position))
            }
            previous = position
            previousStep = step
        }
        #expect(held == 0)
        #expect(largestChange < 0.05)
        #expect(peak > 0.6 && peak < 1)
    }

    @Test func displayInterruptionsHaveAContinuousBound() {
        func inclination(after gap: Double) -> Double {
            var frames = WaterFrames()
            _ = frames.advance(at: 0, gravity: 0, gravityY: -1, lateral: 0, vertical: 0)
            return frames.advance(at: gap, gravity: 1, gravityY: 0, lateral: 0, vertical: 0)
                .inclination.displacement
        }
        #expect(inclination(after: 0) == 0)
        #expect(inclination(after: 0.079) == inclination(after: 0.081))
        #expect(inclination(after: 0.18) == inclination(after: 0.05))
    }
}
