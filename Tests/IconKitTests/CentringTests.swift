import CoreGraphics
import Testing
@testable import IconKit

/// Renders `doc` at 1024 px on black with no shadow and returns how far the ink's centre sits from the
/// canvas centre, in pixels (positive is right and down), plus the ink's size.
private func inkOffset(_ configure: (inout IconDocument) -> Void) throws -> (dx: Double, dy: Double, w: Int, h: Int) {
    var doc = IconDocument()
    doc.backgroundStyle = .solid
    doc.backgroundColor = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    doc.shadowEnabled = false
    doc.scale = 1
    configure(&doc)
    let px = PixelReader(try IconRenderer.squareImage(doc, side: 1024))
    let box = try #require(px.inkBounds(differingFrom: (0, 0, 0, 255)))
    // Pixel centres run 0...1023, so a centred box has (minX + maxX) / 2 == 511.5.
    return (Double(box.minX + box.maxX) / 2 - 511.5, Double(box.minY + box.maxY) / 2 - 511.5,
            box.maxX - box.minX + 1, box.maxY - box.minY + 1)
}

@Test(arguments: ["octagon", "alert-octagon", "square", "circle", "plus"])
func symmetricIconsAreCentred(name: String) throws {
    let o = try inkOffset { $0.glyphKind = .icon; $0.icon = name }
    #expect(abs(o.dx) <= 2 && abs(o.dy) <= 2, "\(name) is off centre by (\(o.dx), \(o.dy))")
    // At size 100% the glyph fills the canvas along its longer side.
    #expect(max(o.w, o.h) >= 1020, "\(name) ink is \(o.w)x\(o.h)")
}

// The test measures the ink's bounding box, so any string should centre, with spaces and emoji too.
// For the system font, image bounds and outlines agree within 2 px, so these cases pass with either
// measurement; the Lucide cases above are the ones that need outline bounds.
@Test(arguments: ["O", "X", "H", "A B", "🟥H🟥"])
func symmetricTextIsCentred(text: String) throws {
    let o = try inkOffset { $0.foregroundKind = .text; $0.text = text; $0.scale = 0.6 }
    #expect(abs(o.dx) <= 2 && abs(o.dy) <= 2, "\(text) is off centre by (\(o.dx), \(o.dy))")
    // At size 60% the ink fits a 614 px box; ink cut off at the canvas edge means a glyph went unmeasured.
    #expect(max(o.w, o.h) <= 620, "\(text) ink is \(o.w)x\(o.h)")
}

@Test func emojiIsCentred() throws {
    // 🟥 is a plain square, so its drawn ink is symmetric.
    let o = try inkOffset { $0.glyphKind = .emoji; $0.emoji = "🟥"; $0.scale = 0.6 }
    #expect(abs(o.dx) <= 2 && abs(o.dy) <= 2, "emoji is off centre by (\(o.dx), \(o.dy))")
}
