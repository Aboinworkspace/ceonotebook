import Foundation

/// Maps stored (light-paper) ink colours to what should be drawn on the current paper.
///
/// Values mirror `pens` in design/tokens.json; `PenPaletteTests` fails if they drift.
/// Decision record: docs/ADR/0003-palette-and-dark-paper.md.
public enum PenPalette {
    public enum Paper: Sendable { case light, dark }

    public struct Pen: Hashable, Sendable {
        public let id: String
        public let light: InkColor
        public let dark: InkColor
    }

    public static let pens: [Pen] = [
        Pen(id: "ink", light: InkColor(rgb: 0x1C1B19), dark: InkColor(rgb: 0xF2EFE9)),
        Pen(id: "blue", light: InkColor(rgb: 0x2E5BFF), dark: InkColor(rgb: 0x7B9CFF)),
        Pen(id: "sky", light: InkColor(rgb: 0x1F7FBF), dark: InkColor(rgb: 0x6DBBEB)),
        Pen(id: "teal", light: InkColor(rgb: 0x1A7A7A), dark: InkColor(rgb: 0x5CC4C0)),
        Pen(id: "green", light: InkColor(rgb: 0x257A4E), dark: InkColor(rgb: 0x7FD3A2)),
        Pen(id: "olive", light: InkColor(rgb: 0x6F8F2A), dark: InkColor(rgb: 0xB5D06A)),
        Pen(id: "amber", light: InkColor(rgb: 0xD99A12), dark: InkColor(rgb: 0xF4C45A)),
        Pen(id: "orange", light: InkColor(rgb: 0xD8702A), dark: InkColor(rgb: 0xF5A46B)),
        Pen(id: "red", light: InkColor(rgb: 0xC4314B), dark: InkColor(rgb: 0xF2808F)),
        Pen(id: "pink", light: InkColor(rgb: 0xB33A70), dark: InkColor(rgb: 0xEE8CB8)),
        Pen(id: "purple", light: InkColor(rgb: 0x6B41C4), dark: InkColor(rgb: 0xB99BF2)),
        Pen(id: "brown", light: InkColor(rgb: 0x7F5A3C), dark: InkColor(rgb: 0xC9A27F))
    ]

    private static let darkByLight: [UInt32: InkColor] = Dictionary(
        uniqueKeysWithValues: pens.map { ($0.light.rgb, $0.dark) }
    )

    /// Colour to draw a stored stroke colour with. Alpha is always kept.
    ///
    /// On dark paper, palette colours swap to their dark partner. Custom colours that would
    /// almost vanish on dark paper (very dark ones) are mirrored in lightness; others draw as stored.
    public static func resolve(_ color: InkColor, on paper: Paper) -> InkColor {
        guard paper == .dark else { return color }
        if let dark = darkByLight[color.rgb] { return dark.withAlpha(color.a) }
        guard relativeLuminance(color) < 0.05 else { return color }
        return InkColor(r: 255 - color.r, g: 255 - color.g, b: 255 - color.b, a: color.a)
    }

    static func relativeLuminance(_ color: InkColor) -> Double {
        func linear(_ channel: UInt8) -> Double {
            let value = Double(channel) / 255
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b)
    }
}
