import Compression
import Foundation

public enum StrokeCodecError: Error, Equatable, Sendable {
    case badMagic
    case unsupportedVersion(UInt16)
    case unsupportedCompression(UInt8)
    case tooLarge
    case decompressionFailed
    case truncated
    case trailingBytes
}

/// Reads and writes `strokes.bin` (format v1, see docs/FILE_FORMAT.md).
///
/// Layout, little-endian:
/// - Header: magic `INKW`, version `u16`, compression `u8` (0 none, 1 LZ4 raw block), body length `u32`.
/// - Body (after decompression): stroke count `u32`, then each stroke:
///   `id 16B · tool u16 · rgba 4B · width f32 · layer u8 · createdAt u64 · pointCount u32 · points`.
/// - Point: `x f32 · y f32 · pressure f16 · tilt f16 · azimuth f16 · t u32` (18 bytes). After the first point
///   of a stroke, `x`, `y` and `t` hold the change from the previous point.
public enum StrokeCodec {
    public enum Compression: UInt8, Sendable {
        case none = 0
        case lz4 = 1
    }

    public static let magic: [UInt8] = Array("INKW".utf8)
    public static let version: UInt16 = 1
    static let headerSize = 11
    static let strokeHeaderSize = 16 + 2 + 4 + 4 + 1 + 8 + 4
    static let pointSize = 18
    /// Refuse bodies claiming more than this, so a corrupt length can't trigger a huge allocation.
    static let maxBodySize = 512 * 1024 * 1024

    // MARK: Encoding

    public static func encode(_ strokes: [Stroke], compression: Compression = .lz4) -> Data {
        let body = encodeBody(strokes)
        var chosen = Compression.none
        var payload = body
        if compression == .lz4, let packed = LZ4.compress(body), packed.count < body.count {
            chosen = .lz4
            payload = packed
        }
        var writer = ByteWriter(capacity: headerSize + payload.count)
        writer.write(magic)
        writer.write(version)
        writer.write(chosen.rawValue)
        writer.write(UInt32(body.count))
        writer.write(payload)
        return writer.data
    }

    static func encodeBody(_ strokes: [Stroke]) -> Data {
        let pointCount = strokes.reduce(0) { $0 + $1.points.count }
        var writer = ByteWriter(capacity: 4 + strokes.count * strokeHeaderSize + pointCount * pointSize)
        writer.write(UInt32(strokes.count))
        for stroke in strokes {
            withUnsafeBytes(of: stroke.id.uuid) { writer.write($0) }
            writer.write(stroke.tool.rawValue)
            writer.write([stroke.color.r, stroke.color.g, stroke.color.b, stroke.color.a])
            writer.write(stroke.width)
            writer.write(stroke.layer)
            writer.write(stroke.createdAt)
            writer.write(UInt32(stroke.points.count))

            // Deltas are taken from the value the decoder will rebuild, not the original,
            // so rounding error never accumulates along a stroke.
            var previousX: Float = 0
            var previousY: Float = 0
            var previousT: UInt32 = 0
            for point in stroke.points {
                let deltaX = point.x - previousX
                let deltaY = point.y - previousY
                writer.write(deltaX)
                writer.write(deltaY)
                writer.write(Half.bits(from: point.pressure))
                writer.write(Half.bits(from: point.tilt))
                writer.write(Half.bits(from: point.azimuth))
                writer.write(point.t &- previousT)
                previousX += deltaX
                previousY += deltaY
                previousT = point.t
            }
        }
        return writer.data
    }

    // MARK: Decoding

    /// Decodes a whole file, throwing on any damage.
    public static func decode(_ data: Data) throws -> [Stroke] {
        let result = decodeRecovering(data)
        if let error = result.error { throw error }
        return result.strokes
    }

    /// Decodes as many complete strokes as the file holds. Never traps, whatever the input.
    /// `error` is set when the file was damaged; `strokes` still holds everything read before the damage.
    public static func decodeRecovering(_ data: Data) -> (strokes: [Stroke], error: StrokeCodecError?) {
        let body: Data
        do {
            body = try readBody(data)
        } catch {
            return ([], error as? StrokeCodecError ?? .truncated)
        }

        var reader = ByteReader(body)
        var strokes: [Stroke] = []
        do {
            let count = try reader.readUInt32()
            // Don't trust `count` for reserving memory; cap it by what could actually fit.
            strokes.reserveCapacity(min(Int(count), reader.remaining / strokeHeaderSize))
            for _ in 0..<count {
                strokes.append(try readStroke(&reader))
            }
            if reader.remaining != 0 { return (strokes, .trailingBytes) }
            return (strokes, nil)
        } catch {
            return (strokes, error as? StrokeCodecError ?? .truncated)
        }
    }

    private static func readBody(_ data: Data) throws -> Data {
        var reader = ByteReader(data)
        guard Array(try reader.readBytes(4)) == magic else { throw StrokeCodecError.badMagic }
        let fileVersion = try reader.readUInt16()
        guard fileVersion == version else { throw StrokeCodecError.unsupportedVersion(fileVersion) }
        let rawCompression = try reader.readUInt8()
        guard let compression = Compression(rawValue: rawCompression) else {
            throw StrokeCodecError.unsupportedCompression(rawCompression)
        }
        let bodyLength = Int(try reader.readUInt32())
        guard bodyLength <= maxBodySize else { throw StrokeCodecError.tooLarge }
        let payload = Data(try reader.readBytes(reader.remaining))

        switch compression {
        case .none:
            guard payload.count == bodyLength else {
                throw payload.count < bodyLength ? StrokeCodecError.truncated : StrokeCodecError.trailingBytes
            }
            return payload
        case .lz4:
            guard let body = LZ4.decompress(payload, expectedSize: bodyLength) else {
                throw StrokeCodecError.decompressionFailed
            }
            return body
        }
    }

    private static func readStroke(_ reader: inout ByteReader) throws -> Stroke {
        let idBytes = Array(try reader.readBytes(16))
        let id = UUID(uuid: (
            idBytes[0], idBytes[1], idBytes[2], idBytes[3], idBytes[4], idBytes[5], idBytes[6], idBytes[7],
            idBytes[8], idBytes[9], idBytes[10], idBytes[11], idBytes[12], idBytes[13], idBytes[14], idBytes[15]
        ))
        let tool = ToolID(rawValue: try reader.readUInt16())
        let rgba = Array(try reader.readBytes(4))
        let width = try reader.readFloat()
        let layer = try reader.readUInt8()
        let createdAt = try reader.readUInt64()
        let pointCount = Int(try reader.readUInt32())
        guard pointCount <= reader.remaining / pointSize else { throw StrokeCodecError.truncated }

        var points: [StrokePoint] = []
        points.reserveCapacity(pointCount)
        var x: Float = 0
        var y: Float = 0
        var t: UInt32 = 0
        for _ in 0..<pointCount {
            x += try reader.readFloat()
            y += try reader.readFloat()
            let pressure = Half.value(from: try reader.readUInt16())
            let tilt = Half.value(from: try reader.readUInt16())
            let azimuth = Half.value(from: try reader.readUInt16())
            t &+= try reader.readUInt32()
            points.append(StrokePoint(x: x, y: y, pressure: pressure, tilt: tilt, azimuth: azimuth, t: t))
        }
        return Stroke(
            id: id,
            tool: tool,
            color: InkColor(r: rgba[0], g: rgba[1], b: rgba[2], a: rgba[3]),
            width: width,
            layer: layer,
            createdAt: createdAt,
            points: points
        )
    }
}

/// Raw LZ4 blocks (no frame) via Apple's Compression framework, so Android/Rust can read them later.
enum LZ4 {
    static func compress(_ input: Data) -> Data? {
        guard !input.isEmpty else { return nil }
        // Worst-case LZ4 expansion is input + input/255 + 16.
        let capacity = input.count + input.count / 255 + 64
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { dst in
            input.withUnsafeBytes { src in
                compression_encode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    src.bindMemory(to: UInt8.self).baseAddress!, input.count,
                    nil, COMPRESSION_LZ4_RAW
                )
            }
        }
        guard written > 0 else { return nil }
        output.count = written
        return output
    }

    static func decompress(_ input: Data, expectedSize: Int) -> Data? {
        if expectedSize == 0 { return input.isEmpty ? Data() : nil }
        guard !input.isEmpty else { return nil }
        var output = Data(count: expectedSize)
        let written = output.withUnsafeMutableBytes { dst in
            input.withUnsafeBytes { src in
                compression_decode_buffer(
                    dst.bindMemory(to: UInt8.self).baseAddress!, expectedSize,
                    src.bindMemory(to: UInt8.self).baseAddress!, input.count,
                    nil, COMPRESSION_LZ4_RAW
                )
            }
        }
        return written == expectedSize ? output : nil
    }
}
