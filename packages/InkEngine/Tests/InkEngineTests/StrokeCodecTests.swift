import Foundation
import Testing
@testable import InkEngine

@Suite struct StrokeCodecTests {
    @Test func emptyPageRoundTrips() throws {
        let data = StrokeCodec.encode([])
        #expect(try StrokeCodec.decode(data).isEmpty)
    }

    @Test(arguments: [StrokeCodec.Compression.none, .lz4])
    func strokesRoundTrip(compression: StrokeCodec.Compression) throws {
        var rng = SeededRandom(seed: 7)
        let original = (0..<40).map { _ in Fixtures.randomStroke(&rng) }
        let decoded = try StrokeCodec.decode(StrokeCodec.encode(original, compression: compression))
        try Fixtures.expectClose(decoded, original)
    }

    @Test func lz4ShrinksRealisticInk() {
        var rng = SeededRandom(seed: 11)
        let strokes = (0..<200).map { _ in Fixtures.randomStroke(&rng) }
        let raw = StrokeCodec.encode(strokes, compression: .none)
        let packed = StrokeCodec.encode(strokes, compression: .lz4)
        #expect(packed.count < raw.count)
        #expect(packed[6] == StrokeCodec.Compression.lz4.rawValue)
    }

    @Test func reencodingDecodedStrokesIsStable() throws {
        var rng = SeededRandom(seed: 3)
        let strokes = (0..<20).map { _ in Fixtures.randomStroke(&rng) }
        let once = try StrokeCodec.decode(StrokeCodec.encode(strokes))
        let twice = try StrokeCodec.decode(StrokeCodec.encode(once))
        try Fixtures.expectClose(twice, once, tolerance: 0)
    }

    @Test func positionErrorDoesNotAccumulateAlongLongStrokes() throws {
        // A 10 000-point stroke far from the origin: closed-loop deltas keep every point within 1 ulp.
        let points = (0..<10_000).map { index in
            StrokePoint(x: 5_000 + Float(index) * 0.137, y: 90_000 - Float(index) * 0.311, t: UInt32(index * 4))
        }
        let stroke = Stroke(tool: .fountainPen, color: InkColor(rgb: 0x1C1B19), width: 2, createdAt: 0, points: points)
        let decoded = try StrokeCodec.decode(StrokeCodec.encode([stroke]))[0]
        for (got, want) in zip(decoded.points, points) {
            #expect(abs(got.x - want.x) <= want.x.ulp)
            #expect(abs(got.y - want.y) <= want.y.ulp)
            #expect(got.t == want.t)
        }
    }

    @Test func timestampsGoingBackwardsSurvive() throws {
        let points = [StrokePoint(x: 0, y: 0, t: 500), StrokePoint(x: 1, y: 1, t: 20), StrokePoint(x: 2, y: 2, t: .max)]
        let stroke = Stroke(tool: .pencil, color: InkColor(rgb: 0), width: 1, createdAt: .max, points: points)
        let decoded = try StrokeCodec.decode(StrokeCodec.encode([stroke]))[0]
        #expect(decoded.points.map(\.t) == [500, 20, .max])
        #expect(decoded.createdAt == .max)
    }

    /// Golden bytes for format v1. If this fails, the on-disk format changed: bump the version,
    /// keep a reader for v1, and add a fixture (CLAUDE.md §12 — ask first).
    @Test func formatV1GoldenBytes() throws {
        let stroke = Stroke(
            id: UUID(uuidString: "00112233-4455-6677-8899-AABBCCDDEEFF")!,
            tool: .ballpoint,
            color: InkColor(r: 0x2E, g: 0x5B, b: 0xFF, a: 0x80),
            width: 2.5,
            layer: 3,
            createdAt: 0x0102_0304_0506_0708,
            points: [
                StrokePoint(x: 10, y: 20, pressure: 0.5, tilt: 1, azimuth: -2, t: 0),
                StrokePoint(x: 12, y: 19, pressure: 1, tilt: 0, azimuth: 0, t: 8)
            ]
        )
        let expected =
            "494e4b57" + "0100" + "00" + "4f000000" +  // INKW, v1, no compression, body 79 bytes
            "01000000" +  // 1 stroke
            "00112233445566778899aabbccddeeff" + "0200" + "2e5bff80" + "00002040" + "03" + "0807060504030201" +
            "02000000" +  // 2 points
            "00002041" + "0000a041" + "0038" + "003c" + "00c0" + "00000000" +
            "00000040" + "000080bf" + "003c" + "0000" + "0000" + "08000000"
        let data = StrokeCodec.encode([stroke], compression: .none)
        #expect(data.map { String(format: "%02x", $0) }.joined() == expected)
        #expect(try StrokeCodec.decode(data) == [stroke])
    }
}

@Suite struct StrokeCodecCorruptionTests {
    @Test func rejectsWrongMagic() {
        var data = StrokeCodec.encode([])
        data[0] = 0x58
        #expect(throws: StrokeCodecError.badMagic) { try StrokeCodec.decode(data) }
    }

    @Test func rejectsNewerVersion() {
        var data = StrokeCodec.encode([])
        data[4] = 2
        #expect(throws: StrokeCodecError.unsupportedVersion(2)) { try StrokeCodec.decode(data) }
    }

    @Test func rejectsHugeDeclaredBody() {
        var writer = ByteWriter()
        writer.write(StrokeCodec.magic)
        writer.write(StrokeCodec.version)
        writer.write(UInt8(1))
        writer.write(UInt32.max)
        #expect(throws: StrokeCodecError.tooLarge) { try StrokeCodec.decode(writer.data) }
    }

    @Test func truncatedFileKeepsCompleteStrokes() {
        var rng = SeededRandom(seed: 5)
        let strokes = (0..<10).map { _ in Fixtures.randomStroke(&rng) }
        let data = StrokeCodec.encode(strokes, compression: .none)
        // Cut into the last stroke. The header's length is now wrong, so rebuild a header for the shorter body.
        let body = data.dropFirst(StrokeCodec.headerSize).dropLast(5)
        var writer = ByteWriter()
        writer.write(StrokeCodec.magic)
        writer.write(StrokeCodec.version)
        writer.write(UInt8(0))
        writer.write(UInt32(body.count))
        writer.write(body)

        let result = StrokeCodec.decodeRecovering(writer.data)
        #expect(result.error == .truncated)
        #expect(result.strokes.count == 9)
        #expect(result.strokes.map(\.id) == strokes.prefix(9).map(\.id))
    }

    @Test func randomCorruptionNeverCrashes() {
        var rng = SeededRandom(seed: 42)
        let strokes = (0..<30).map { _ in Fixtures.randomStroke(&rng) }
        for compression in [StrokeCodec.Compression.none, .lz4] {
            let valid = StrokeCodec.encode(strokes, compression: compression)
            for _ in 0..<2_000 {
                var damaged = valid
                for _ in 0..<Int.random(in: 1...8, using: &rng) {
                    let index = Int.random(in: 0..<damaged.count, using: &rng)
                    damaged[index] = UInt8.random(in: 0...255, using: &rng)
                }
                if Bool.random(using: &rng) {
                    damaged = damaged.prefix(Int.random(in: 0...damaged.count, using: &rng))
                }
                let result = StrokeCodec.decodeRecovering(damaged)
                #expect(result.strokes.count <= strokes.count || result.error != nil)
            }
        }
    }

    @Test func randomBytesNeverCrash() {
        var rng = SeededRandom(seed: 99)
        for _ in 0..<5_000 {
            var bytes = (0..<Int.random(in: 0...256, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) }
            if bytes.count >= 6, Bool.random(using: &rng) {  // valid prefix so the body parser gets exercised
                bytes.replaceSubrange(0..<6, with: StrokeCodec.magic + [1, 0])
            }
            _ = StrokeCodec.decodeRecovering(Data(bytes))
        }
    }
}
