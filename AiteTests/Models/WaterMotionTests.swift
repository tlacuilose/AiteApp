import Foundation
import Testing
@testable import Aite

struct WaterMotionTests {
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
