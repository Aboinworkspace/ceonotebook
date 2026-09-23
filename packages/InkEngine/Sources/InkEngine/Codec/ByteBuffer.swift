import Foundation

/// Little-endian writer for the stroke format.
struct ByteWriter {
    private(set) var data = Data()

    init(capacity: Int = 0) { data.reserveCapacity(capacity) }

    mutating func write(_ value: UInt8) { data.append(value) }
    mutating func write(_ value: UInt16) { append(value.littleEndian) }
    mutating func write(_ value: UInt32) { append(value.littleEndian) }
    mutating func write(_ value: UInt64) { append(value.littleEndian) }
    mutating func write(_ value: Float) { write(value.bitPattern) }
    mutating func write(_ bytes: some Sequence<UInt8>) { data.append(contentsOf: bytes) }

    private mutating func append<T: FixedWidthInteger>(_ value: T) {
        withUnsafeBytes(of: value) { data.append(contentsOf: $0) }
    }
}

/// Bounds-checked little-endian reader. Every read throws instead of trapping on short input,
/// so corrupted files can never crash the app.
struct ByteReader {
    private let bytes: [UInt8]
    private(set) var offset = 0

    init(_ data: Data) { bytes = [UInt8](data) }

    var remaining: Int { bytes.count - offset }

    mutating func readUInt8() throws -> UInt8 {
        try ensure(1)
        defer { offset += 1 }
        return bytes[offset]
    }

    mutating func readUInt16() throws -> UInt16 { try readInteger() }
    mutating func readUInt32() throws -> UInt32 { try readInteger() }
    mutating func readUInt64() throws -> UInt64 { try readInteger() }
    mutating func readFloat() throws -> Float { Float(bitPattern: try readUInt32()) }

    mutating func readBytes(_ count: Int) throws -> ArraySlice<UInt8> {
        try ensure(count)
        defer { offset += count }
        return bytes[offset..<offset + count]
    }

    private mutating func readInteger<T: FixedWidthInteger>() throws -> T {
        let size = MemoryLayout<T>.size
        try ensure(size)
        var value: T = 0
        for index in 0..<size {
            value |= T(bytes[offset + index]) << (index * 8)
        }
        offset += size
        return value
    }

    private func ensure(_ count: Int) throws {
        guard count >= 0, count <= remaining else { throw StrokeCodecError.truncated }
    }
}
