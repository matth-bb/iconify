import CoreGraphics
import Testing
@testable import IconKit

private let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
private let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)

private func square(_ doc: IconDocument) throws -> CGImage { try IconRenderer.squareImage(doc, side: 1024) }

private func solidDoc(_ color: CGColor = red) -> IconDocument {
    var doc = IconDocument()
    doc.backgroundStyle = .solid
    doc.backgroundColor = color
    doc.shadowEnabled = false
    return doc
}

@Test func squareImageIsOpaque1024Square() throws {
    let image = try square(IconDocument())
    #expect(image.width == 1024 && image.height == 1024)
    #expect([.none, .noneSkipLast, .noneSkipFirst].contains(image.alphaInfo))
}

@Test func solidBackgroundFillsCorners() throws {
    let px = PixelReader(try square(solidDoc()))
    for (x, y) in [(0, 0), (1023, 0), (0, 1023), (1023, 1023)] {
        let p = px.rgba(x, y)
        #expect(p.r == 255 && p.g == 0 && p.b == 0)
    }
}

@Test(arguments: [(0.0, true), (90.0, false)])
func gradientRunsAlongAngle(angle: Double, horizontal: Bool) throws {
    var doc = solidDoc()
    doc.backgroundStyle = .linear
    doc.gradientEndColor = blue
    doc.gradientAngle = angle
    doc.scale = 0.01
    let px = PixelReader(try square(doc))
    // Colour 1 at the left (0°) or top (90°) edge, Colour 2 at the opposite edge.
    let start = horizontal ? px.rgba(2, 512) : px.rgba(512, 2)
    let end = horizontal ? px.rgba(1021, 512) : px.rgba(512, 1021)
    #expect(start.r > 240 && start.b < 15)
    #expect(end.b > 240 && end.r < 15)
}

@Test func diagonalGradientReachesTheCorners() throws {
    var doc = solidDoc()
    doc.backgroundStyle = .linear
    doc.gradientEndColor = blue
    doc.gradientAngle = 45
    doc.scale = 0.01
    let px = PixelReader(try square(doc))
    // 0° runs left to right and 90° top to bottom, so 45° runs from the top-left corner to the bottom-right.
    let start = px.rgba(0, 0), end = px.rgba(1023, 1023)
    #expect(start.r > 240 && start.b < 15)
    #expect(end.b > 240 && end.r < 15)
}

@Test func emojiDrawsInTheCentre() throws {
    var doc = solidDoc()
    doc.glyphKind = .emoji
    let px = PixelReader(try square(doc))
    let centre = try #require(px.inkCentre(differingFrom: (255, 0, 0, 255)))
    #expect(abs(centre.x - 512) < 40 && abs(centre.y - 512) < 40)
}

@Test func offsetMovesTheForegroundRightAndDown() throws {
    var doc = solidDoc()
    doc.foregroundKind = .text
    doc.text = "X"
    doc.scale = 0.3
    doc.offset = CGPoint(x: 0.25, y: 0.25)
    let px = PixelReader(try square(doc))
    let centre = try #require(px.inkCentre(differingFrom: (255, 0, 0, 255)))
    #expect(abs(centre.x - 768) < 30 && abs(centre.y - 768) < 30)
}

@Test func shadowDarkensBelowTheForeground() throws {
    var doc = solidDoc(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    doc.foregroundKind = .text
    doc.text = "X"
    doc.textColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)  // white on white: only the shadow shows
    doc.scale = 0.5
    let plain = PixelReader(try square(doc))
    doc.shadowEnabled = true
    doc.shadowStrength = 1
    let shadowed = PixelReader(try square(doc))
    #expect(plain.inkCentre(differingFrom: (255, 255, 255, 255)) == nil)
    let centre = try #require(shadowed.inkCentre(differingFrom: (255, 255, 255, 255)))
    #expect(centre.y > 512)  // the shadow falls downward
}

@Test(arguments: ["", "  \n"])
func blankTextDrawsTheBackgroundAlone(text: String) throws {
    var doc = solidDoc()
    doc.foregroundKind = .text
    doc.text = text
    doc.shadowEnabled = true  // a text shadow would show if anything were drawn
    #expect(PixelReader(try square(doc)).inkCentre(differingFrom: (255, 0, 0, 255)) == nil)
}

// None, and Image with no image chosen yet, both draw the background alone, in every export.
@Test(arguments: [IconDocument.ForegroundKind.none, .image])
func noForegroundDrawsTheBackgroundAlone(kind: IconDocument.ForegroundKind) throws {
    var doc = solidDoc()
    doc.foregroundKind = kind
    doc.shadowEnabled = true  // a foreground shadow would show if anything were drawn
    let square = PixelReader(try IconRenderer.squareImage(doc, side: 1024))
    #expect(square.inkCentre(differingFrom: (255, 0, 0, 255)) == nil)
    // The Mac icon is the plain red body: its centre matches the body's edge.
    let mac = PixelReader(try IconRenderer.macImage(doc))
    #expect(mac.rgba(512, 512) == mac.rgba(512, 100))
}

@Test func importedImageIsDrawn() throws {
    let ctx = try IconRenderer.makeContext(side: 1024, alpha: false)
    ctx.setFillColor(blue)
    ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    var doc = solidDoc()
    doc.foregroundKind = .image
    doc.image = ForegroundImage(cgImage: try IconRenderer.image(from: ctx), name: "blue")
    doc.scale = 0.5
    let px = PixelReader(try square(doc))
    #expect(px.rgba(512, 512).b > 240)
    #expect(px.rgba(10, 10).r == 255)
}

@Test func squareImageHonoursSmallSides() throws {
    let image = try IconRenderer.squareImage(solidDoc(), side: 87)
    #expect(image.width == 87 && image.height == 87)
    #expect(PixelReader(image).rgba(0, 0).r == 255)
}

@Test func macImageHasTransparentPaddingAndCorners() throws {
    var doc = solidDoc()
    doc.scale = 0.01
    let px = PixelReader(try IconRenderer.macImage(doc))
    #expect(px.width == 1024 && px.height == 1024)
    // Canvas corners, and the left and right padding, are fully transparent.
    for (x, y) in [(0, 0), (1023, 0), (0, 1023), (1023, 1023), (20, 512), (1003, 512)] {
        #expect(px.rgba(x, y).a == 0, "pixel (\(x), \(y))")
    }
    // Inside the body's bounding box but outside its rounded corner: little more than faint shadow.
    #expect(px.rgba(90, 90).a < 40)
    // The body itself is opaque artwork.
    let inside = px.rgba(512, 300)  // away from the tiny foreground at the centre
    #expect(inside.a == 255 && inside.r == 255)
    #expect(px.rgba(100, 512).a == 255)
}

@Test func macShadowFallsBelowTheBody() throws {
    var doc = solidDoc()
    doc.scale = 0.01
    let px = PixelReader(try IconRenderer.macImage(doc))
    // The body spans rows 80...943 from the top. Just below it the shadow peaks at about 30%.
    let below = (944...950).map { px.rgba(512, $0).a }.max()!
    #expect((64...90).contains(below), "peak shadow alpha \(below)")
    // The shadow is offset downward, so it is weaker just above the body than just below it.
    let above = (73...79).map { px.rgba(512, $0).a }.max()!
    #expect(above < below)
    // It fades out before the canvas edge.
    #expect(px.rgba(512, 1020).a < 10)
}

@Test func macArtworkIsFittedIntoTheBody() throws {
    let ctx = try IconRenderer.makeContext(side: 1024, alpha: false)
    ctx.setFillColor(blue)
    ctx.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
    var doc = solidDoc()
    doc.foregroundKind = .image
    doc.image = ForegroundImage(cgImage: try IconRenderer.image(from: ctx), name: "blue")
    doc.scale = 0.5
    let px = PixelReader(try IconRenderer.macImage(doc))
    // Half of the 864 px body, centred on it: the blue square spans pixels 296...728.
    for x in [300, 724] { #expect(px.rgba(x, 512).b > 240, "x \(x)") }
    for x in [290, 734] { #expect(px.rgba(x, 512).r > 240, "x \(x)") }
    // No see-through band along the top of the body.
    #expect(px.rgba(512, 85).a == 255)
}

@Test func radialCentreIsColourOneAndFarCornerIsColourTwo() throws {
    var doc = solidDoc()
    doc.backgroundStyle = .radial
    doc.gradientEndColor = blue
    doc.radialCenter = CGPoint(x: 0.25, y: 0.25)
    doc.scale = 0.01
    let px = PixelReader(try square(doc))
    let centre = px.rgba(256, 256)  // a quarter of the way in from the top-left
    #expect(centre.r > 245 && centre.b < 10)
    let far = px.rgba(1023, 1023)  // the corner farthest from the centre
    #expect(far.b > 245 && far.r < 10)
}

@Test func meshIsTheSameForASeedAndChangesWithIt() throws {
    var doc = solidDoc()
    doc.backgroundStyle = .mesh
    doc.gradientEndColor = blue
    doc.scale = 0.01
    func pixels(_ seed: UInt64) throws -> [Int] {
        doc.meshSeed = seed
        let px = PixelReader(try square(doc))
        return stride(from: 0, to: 1024, by: 32).flatMap { y in stride(from: 0, to: 1024, by: 32).map { px.rgba($0, y).b } }
    }
    let first = try pixels(7)
    #expect(try pixels(7) == first)
    #expect(try pixels(8) != first)
    // It blends the two colours rather than drawing one flat colour.
    #expect(first.max()! - first.min()! > 40)
}

// The angle dial places its dot along linearDirection, so the rendered gradient must end in Colour 2
// in that direction and start in Colour 1 in the opposite one.
@Test(arguments: [0.0, 45.0, 90.0, 180.0, 270.0])
func linearDirectionMatchesTheRenderedGradient(angle: Double) throws {
    var doc = solidDoc()
    doc.backgroundStyle = .linear
    doc.gradientEndColor = blue
    doc.gradientAngle = angle
    doc.scale = 0.01
    let px = PixelReader(try square(doc))
    let d = IconDocument.linearDirection(degrees: angle)
    let towards = px.rgba(Int(511.5 + 480 * d.dx), Int(511.5 + 480 * d.dy))
    let away = px.rgba(Int(511.5 - 480 * d.dx), Int(511.5 - 480 * d.dy))
    #expect(towards.b > 200 && towards.r < 55, "angle \(angle): towards the dot is \(towards)")
    #expect(away.r > 200 && away.b < 55, "angle \(angle): away from the dot is \(away)")
    // The dial turns a drag position back into the same angle.
    #expect(abs(IconDocument.linearAngle(dx: d.dx, dy: d.dy) - angle.truncatingRemainder(dividingBy: 360)) < 1e-9)
}

@Test func radialReachIsTheFarthestCorner() {
    #expect(abs(IconDocument.radialReach(centre: CGPoint(x: 0.5, y: 0.5)) - 0.5.squareRoot()) < 1e-12)
    #expect(abs(IconDocument.radialReach(centre: CGPoint(x: 0, y: 0)) - 2.0.squareRoot()) < 1e-12)
    #expect(abs(IconDocument.radialReach(centre: CGPoint(x: 0.25, y: 1)) - hypot(0.75, 1)) < 1e-12)
}

@Test(arguments: [(88.0, 90.0), (93.5, 90.0), (95.0, 95.0), (2.0, 0.0), (357.0, 0.0), (183.0, 180.0), (45.0, 45.0), (360.0, 0.0)])
func draggedAnglesStickToTheFourDirections(dragged: Double, expected: Double) {
    #expect(IconDocument.snappedLinearAngle(dragged) == expected)
}

@Test func aGlyphWithNoInkFailsLoudly() {
    // Blank text is drawn as the background alone, so an empty emoji is the case that still reaches the ink check.
    var doc = solidDoc()
    doc.foregroundKind = .glyph
    doc.glyphKind = .emoji
    doc.emoji = ""
    #expect(throws: IconRenderError.emptyForeground) { try square(doc) }
}
