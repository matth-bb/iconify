import CoreGraphics
import Testing
@testable import IconKit

private func randomised(seed: UInt64) -> IconDocument {
    var doc = IconDocument()
    doc.name = "Kept"
    doc.shadowEnabled = false
    var rng = SplitMix64(seed: seed)
    doc.randomise(using: &rng)
    return doc
}

@Test func randomisingWithAFixedSeedIsRepeatable() {
    let a = randomised(seed: 42), b = randomised(seed: 42)
    #expect(a.backgroundStyle == b.backgroundStyle && a.backgroundColor == b.backgroundColor)
    #expect(a.gradientEndColor == b.gradientEndColor && a.gradientAngle == b.gradientAngle)
    #expect(a.radialCenter == b.radialCenter && a.meshSeed == b.meshSeed)
    #expect(a.icon == b.icon && a.iconColor == b.iconColor && a.scale == b.scale)
}

@Test(arguments: 0..<40)
func randomisingMakesAValidReadableIcon(seed: UInt64) throws {
    let doc = randomised(seed: seed)
    #expect(doc.name == "Kept" && !doc.shadowEnabled)  // left alone
    #expect(doc.foregroundKind == .glyph && doc.glyphKind == .icon && LucideIcons.icon(named: doc.icon) != nil)
    #expect(Palette.index(of: doc.backgroundColor) != nil && Palette.index(of: doc.iconColor) != nil)
    #expect((0.45...0.7).contains(doc.scale) && doc.offset == .zero)
    // Readable: the icon colour meets the target against every background colour, or no preset could.
    func worst(_ c: CGColor) -> Double { Palette.worstContrast(c, against: doc.backgroundSamples) }
    let best = Palette.colours.map { worst($0.cgColor) }.max()!
    #expect(worst(doc.iconColor) >= IconDocument.readableContrast || worst(doc.iconColor) == best)
    _ = try IconRenderer.macImage(doc)  // and it draws
}

@Test func paletteRecognisesItsOwnColoursOnly() {
    #expect(Palette.index(of: Palette.colours[5].cgColor) == 5)
    #expect(Palette.index(of: CGColor(srgbRed: 0.5, green: 0.1, blue: 0.9, alpha: 1)) == nil)
    #expect(abs(Palette.contrast(Palette.colours[0].cgColor, CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)) - 21) < 0.01)
}

@Test func backgroundSamplesAndWorstContrastFollowTheirRules() {
    let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1), black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    var doc = IconDocument()
    doc.backgroundColor = white
    doc.gradientEndColor = black
    doc.backgroundStyle = .solid
    #expect(doc.backgroundSamples == [white])
    for style in [IconDocument.BackgroundStyle.linear, .radial, .mesh] {
        doc.backgroundStyle = style
        #expect(doc.backgroundSamples.count == 5 && doc.backgroundSamples.first == white && doc.backgroundSamples.last == black)
    }
    // White on a white-to-black gradient is only as readable as it is against the white end.
    #expect(abs(Palette.worstContrast(white, against: [black, white, black]) - 1) < 1e-9)  // the worst sits mid-list
}

@Test func aGradientsMiddleCountsForReadability() {
    // Grey clears 3:1 against both white and near-black, but sits on the grey middle of a gradient between them.
    var doc = IconDocument()
    doc.backgroundStyle = .linear
    doc.backgroundColor = Palette.colours[0].cgColor  // White
    doc.gradientEndColor = Palette.colours[3].cgColor  // Near-black
    let grey = Palette.colours[2].cgColor
    let ends = [doc.backgroundColor, doc.gradientEndColor]
    #expect(Palette.worstContrast(grey, against: ends) >= IconDocument.readableContrast)
    #expect(Palette.worstContrast(grey, against: doc.backgroundSamples) < IconDocument.readableContrast)
}

@Test func fiveSamplesAreEnoughForEveryPalettePair() {
    // A colour accepted on the five samples stays readable on a fine sweep of the same gradient.
    let colours = Palette.colours.map(\.cgColor)
    for a in colours.indices {
        for b in colours.indices where b != a {
            var doc = IconDocument()
            doc.backgroundStyle = .linear  // a gradient, so the five samples are what's being checked
            doc.backgroundColor = colours[a]
            doc.gradientEndColor = colours[b]
            let fine = (0...100).map { Palette.blend(colours[a], colours[b], Double($0) / 100) }
            for icon in colours where Palette.worstContrast(icon, against: doc.backgroundSamples) >= IconDocument.readableContrast {
                #expect(Palette.worstContrast(icon, against: fine) >= IconDocument.readableContrast)
            }
        }
    }
}
