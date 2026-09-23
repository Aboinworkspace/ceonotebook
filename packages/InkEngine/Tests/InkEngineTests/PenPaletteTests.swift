import Foundation
import Testing
@testable import InkEngine

@Suite struct PenPaletteTests {
    @Test func lightPaperDrawsStoredColour() {
        let custom = InkColor(rgb: 0x123456, alpha: 99)
        #expect(PenPalette.resolve(custom, on: .light) == custom)
    }

    @Test func paletteColoursSwapOnDarkPaperAndKeepAlpha() {
        for pen in PenPalette.pens {
            #expect(PenPalette.resolve(pen.light.withAlpha(102), on: .dark) == pen.dark.withAlpha(102))
        }
    }

    @Test func nearBlackCustomInkStaysVisibleOnDarkPaper() {
        let resolved = PenPalette.resolve(InkColor(rgb: 0x050505), on: .dark)
        #expect(resolved == InkColor(rgb: 0xFAFAFA))
    }

    @Test func midToneCustomInkIsUnchanged() {
        let colour = InkColor(rgb: 0x808080)
        #expect(PenPalette.resolve(colour, on: .dark) == colour)
    }

    /// Keeps the Swift palette in step with design/tokens.json.
    @Test func matchesDesignTokens() throws {
        let tokensURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().appendingPathComponent("../../../../design/tokens.json").standardized
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: tokensURL)) as? [String: Any]
        let items = try #require((json?["pens"] as? [String: Any])?["items"] as? [[String: String]])
        let fromTokens = items.map { item in
            PenPalette.Pen(id: item["id"]!, light: InkColor(rgb: hex(item["light"]!)), dark: InkColor(rgb: hex(item["dark"]!)))
        }
        #expect(fromTokens == PenPalette.pens)
    }

    private func hex(_ value: String) -> UInt32 { UInt32(value.dropFirst(), radix: 16)! }
}
