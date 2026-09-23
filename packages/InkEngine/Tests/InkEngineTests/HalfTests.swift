import Testing
@testable import InkEngine

@Suite struct HalfTests {
    @Test(arguments: [
        (Float(0), UInt16(0x0000)), (-0.0, 0x8000), (1, 0x3C00), (-2, 0xC000), (0.5, 0x3800),
        (65504, 0x7BFF), (70000, 0x7C00), (.infinity, 0x7C00), (-.infinity, 0xFC00),
        (0.000_060_975_55, 0x03FF), (0.000_000_059_604_645, 0x0001), (1e-9, 0x0000)
    ])
    func knownValues(value: Float, bits: UInt16) {
        #expect(Half.bits(from: value) == bits)
    }

    @Test func nanStaysNaN() {
        #expect(Half.value(from: Half.bits(from: .nan)).isNaN)
    }

    @Test func roundsToNearestEven() {
        // 1 + 2^-11 is exactly halfway between 1 and the next half (1 + 2^-10): ties go to even (1).
        #expect(Half.bits(from: 1 + 0x1p-11) == 0x3C00)
        // 1 + 3·2^-11 is halfway between 1 + 2^-10 (odd) and 1 + 2^-9 (even): rounds up.
        #expect(Half.bits(from: 1 + 3 * 0x1p-11) == 0x3C02)
    }

    @Test func everyHalfValueRoundTrips() {
        for bits in UInt16.min...UInt16.max {
            let value = Half.value(from: bits)
            if value.isNaN { continue }
            #expect(Half.bits(from: value) == bits)
        }
    }

    @Test func matchesHardwareFloat16WhereAvailable() {
        #if arch(arm64)
        var rng = SeededRandom(seed: 1)
        for _ in 0..<100_000 {
            let value = Float(bitPattern: UInt32.random(in: 0...UInt32.max, using: &rng))
            if value.isNaN { continue }
            #expect(Half.bits(from: value) == Float16(value).bitPattern)
        }
        #endif
    }
}
