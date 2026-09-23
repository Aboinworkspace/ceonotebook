import Foundation

/// One sampled point of a stroke, in page coordinates (points).
///
/// `pressure` is 0...1, `tilt` and `azimuth` are radians. They are stored as half floats on disk,
/// so values read back from a file carry half-float precision.
public struct StrokePoint: Hashable, Sendable {
    public var x: Float
    public var y: Float
    public var pressure: Float
    public var tilt: Float
    public var azimuth: Float
    /// Milliseconds since the stroke started.
    public var t: UInt32

    public init(x: Float, y: Float, pressure: Float = 1, tilt: Float = 0, azimuth: Float = 0, t: UInt32 = 0) {
        self.x = x
        self.y = y
        self.pressure = pressure
        self.tilt = tilt
        self.azimuth = azimuth
        self.t = t
    }
}

/// 8-bit RGBA colour, stored as the light-paper value. See `PenPalette` for dark paper.
public struct InkColor: Hashable, Sendable {
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var a: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    /// `0xRRGGBB`, fully opaque.
    public init(rgb: UInt32, alpha: UInt8 = 255) {
        self.init(r: UInt8((rgb >> 16) & 0xFF), g: UInt8((rgb >> 8) & 0xFF), b: UInt8(rgb & 0xFF), a: alpha)
    }

    public var rgb: UInt32 { UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b) }

    public func withAlpha(_ alpha: UInt8) -> InkColor { InkColor(r: r, g: g, b: b, a: alpha) }
}

/// Identifies the brush that drew a stroke. Values are persisted — never renumber.
public struct ToolID: RawRepresentable, Hashable, Sendable {
    public var rawValue: UInt16
    public init(rawValue: UInt16) { self.rawValue = rawValue }

    public static let fountainPen = ToolID(rawValue: 1)
    public static let ballpoint = ToolID(rawValue: 2)
    public static let pencil = ToolID(rawValue: 3)
    public static let marker = ToolID(rawValue: 4)
    public static let highlighter = ToolID(rawValue: 5)
}

public struct Stroke: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var tool: ToolID
    public var color: InkColor
    /// Base width in points; the renderer scales it by pressure.
    public var width: Float
    public var layer: UInt8
    /// Milliseconds since 1970. Used to line strokes up with audio and for time-lapse replay.
    public var createdAt: UInt64
    public var points: [StrokePoint]

    public init(
        id: UUID = UUID(),
        tool: ToolID,
        color: InkColor,
        width: Float,
        layer: UInt8 = 0,
        createdAt: UInt64,
        points: [StrokePoint]
    ) {
        self.id = id
        self.tool = tool
        self.color = color
        self.width = width
        self.layer = layer
        self.createdAt = createdAt
        self.points = points
    }

    /// Axis-aligned bounds of the sampled points, ignoring width. `nil` for an empty stroke.
    public var bounds: (minX: Float, minY: Float, maxX: Float, maxY: Float)? {
        guard let first = points.first else { return nil }
        var box = (minX: first.x, minY: first.y, maxX: first.x, maxY: first.y)
        for point in points.dropFirst() {
            box.minX = min(box.minX, point.x)
            box.minY = min(box.minY, point.y)
            box.maxX = max(box.maxX, point.x)
            box.maxY = max(box.maxY, point.y)
        }
        return box
    }
}
