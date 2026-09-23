import Foundation
import Testing
@testable import InkEngine

/// Deterministic generator so fuzz failures reproduce.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {  // SplitMix64
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum Fixtures {
    /// A plausible handwriting stroke: a wobbly path with smoothly changing pressure, sampled at 240 Hz.
    static func randomStroke(_ rng: inout SeededRandom) -> Stroke {
        let count = Int.random(in: 1...300, using: &rng)
        var x = Float.random(in: 0...2_000, using: &rng)
        var y = Float.random(in: 0...3_000, using: &rng)
        var t: UInt32 = 0
        let points = (0..<count).map { index -> StrokePoint in
            x += Float.random(in: -3...3, using: &rng)
            y += Float.random(in: -3...3, using: &rng)
            t += UInt32.random(in: 3...5, using: &rng)
            return StrokePoint(
                x: x,
                y: y,
                pressure: 0.5 + 0.4 * sin(Float(index) / 20),
                tilt: Float.random(in: 0...1.5, using: &rng),
                azimuth: Float.random(in: -3.14...3.14, using: &rng),
                t: t
            )
        }
        let pen = PenPalette.pens.randomElement(using: &rng)!
        return Stroke(
            id: UUID(),
            tool: ToolID(rawValue: UInt16.random(in: 1...5, using: &rng)),
            color: pen.light,
            width: Float.random(in: 0.5...12, using: &rng),
            layer: UInt8.random(in: 0...3, using: &rng),
            createdAt: UInt64.random(in: 1_700_000_000_000...1_900_000_000_000, using: &rng),
            points: points
        )
    }

    /// Compares strokes allowing for half-float rounding of pressure/tilt/azimuth and float rounding of positions.
    static func expectClose(_ got: [Stroke], _ want: [Stroke], tolerance: Float = 1e-3) throws {
        try #require(got.count == want.count)
        for (lhs, rhs) in zip(got, want) {
            #expect(lhs.id == rhs.id)
            #expect(lhs.tool == rhs.tool)
            #expect(lhs.color == rhs.color)
            #expect(lhs.width == rhs.width)
            #expect(lhs.layer == rhs.layer)
            #expect(lhs.createdAt == rhs.createdAt)
            try #require(lhs.points.count == rhs.points.count)
            for (a, b) in zip(lhs.points, rhs.points) {
                #expect(abs(a.x - b.x) <= tolerance)
                #expect(abs(a.y - b.y) <= tolerance)
                #expect(a.pressure == Half.quantize(b.pressure))
                #expect(a.tilt == Half.quantize(b.tilt))
                #expect(a.azimuth == Half.quantize(b.azimuth))
                #expect(a.t == b.t)
            }
        }
    }
}
