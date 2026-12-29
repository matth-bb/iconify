import CoreGraphics
import CoreText
import SwiftUI
import Testing
@testable import IconKit

@Test func lucideLoadsOneEntryPerGlyph() {
    // 2,544 names in codepoints.json share 2,225 code points; 19 of those (brand logos) have no glyph.
    #expect(LucideIcons.all.count == 2206)
    #expect(LucideIcons.icon(named: "github") == nil)
    #expect(Set(LucideIcons.all.map(\.character)).count == LucideIcons.all.count)
    #expect(LucideIcons.icon(named: "rocket") != nil)
    #expect(LucideIcons.icon(named: "no-such-icon") == nil)
}

@Test func lucideSearchMatchesNamesAndAliases() {
    #expect(LucideIcons.search("rocket").map(\.name).contains("rocket"))
    #expect(LucideIcons.search("ROCK").map(\.name).contains("rocket"))
    #expect(LucideIcons.search("").count == LucideIcons.all.count)
}

@Test func lucideFontHasAGlyphForEveryIcon() {
    let font = LucideIcons.font(size: 24)
    #expect(CTFontCopyPostScriptName(font) as String != "LastResort")
    let missing = LucideIcons.all.filter { !LucideIcons.hasGlyph($0.character, in: font) }
    #expect(missing.isEmpty, "no glyph for \(missing.map(\.name))")
}

@Test func iconDrawsInItsColour() throws {
    var doc = IconDocument()
    doc.backgroundStyle = .solid
    doc.backgroundColor = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    doc.glyphKind = .icon
    doc.icon = "square"
    doc.iconColor = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    doc.shadowEnabled = false
    let px = PixelReader(try IconRenderer.squareImage(doc, side: 1024))
    let centre = try #require(px.inkCentre(differingFrom: (0, 0, 0, 255)))
    #expect(abs(centre.x - 512) < 40 && abs(centre.y - 512) < 40)
    // Somewhere on the drawn outline the pixels are the chosen green.
    let green = (0..<1024).contains { x in let p = px.rgba(x, 512); return p.g > 200 && p.r < 60 && p.b < 60 }
    #expect(green)
}

@Test func unknownIconFailsLoudly() {
    var doc = IconDocument()
    doc.glyphKind = .icon
    doc.icon = "no-such-icon"
    #expect(throws: IconRenderError.unknownIcon("no-such-icon")) { try IconRenderer.squareImage(doc, side: 60) }
}

@MainActor @Test func swiftUIDrawsTheUnregisteredIconFont() throws {
    // The pickers show icons through SwiftUI's Font(CTFont) with a font built from the bundled bytes.
    // Lucide's characters are in the Private Use Area, where any fallback font draws the same box for
    // every character, so two different icons drawing differently proves the Lucide font is used.
    func draw(_ name: String) throws -> [Int] {
        let icon = try #require(LucideIcons.icon(named: name))
        let renderer = ImageRenderer(content: Text(icon.character).font(Font(LucideIcons.font(size: 40)))
            .foregroundStyle(.black).frame(width: 60, height: 60).background(.white))
        let px = PixelReader(try #require(renderer.cgImage))
        return (0..<px.height).flatMap { y in (0..<px.width).map { px.rgba($0, y).r } }
    }
    let rocket = try draw("rocket")
    #expect(rocket.contains { $0 < 128 })  // something is drawn
    #expect(rocket != (try draw("house")))
}

@Test func newDocumentShowsTheLucideRocket() throws {
    let doc = IconDocument()
    #expect(doc.foregroundKind == .glyph && doc.glyphKind == .icon && doc.icon == "rocket")
    _ = try IconRenderer.macImage(doc)  // throws unknownIcon if "rocket" ever leaves the bundled mapping
}
