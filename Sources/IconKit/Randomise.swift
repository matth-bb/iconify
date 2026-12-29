import CoreGraphics

extension IconDocument {
    /// The contrast a randomised icon colour aims for against every background colour (WCAG's large-text level).
    static let readableContrast = 3.0

    /// The colours a centred icon can sit on: Solid's one colour, or points along the gradient, because its middle,
    /// not just its two ends, is right behind the icon.
    var backgroundSamples: [CGColor] {
        guard backgroundStyle != .solid else { return [backgroundColor] }
        return [0, 0.25, 0.5, 0.75, 1].map { Palette.blend(backgroundColor, gradientEndColor, $0) }
    }

    /// Picks a random background (type, palette colours, angle, centre or mesh) and a random Lucide icon in a
    /// palette colour that stands out from it. The name, shadow, text, emoji and image are left as they are.
    public mutating func randomise<G: RandomNumberGenerator>(using rng: inout G) {
        backgroundStyle = [.solid, .linear, .radial, .mesh].randomElement(using: &rng)!
        let pair = Palette.colours.shuffled(using: &rng).prefix(2).map(\.cgColor)
        backgroundColor = pair[0]
        gradientEndColor = pair[1]
        gradientAngle = Double(Int.random(in: 0..<360, using: &rng))
        radialCenter = CGPoint(x: .random(in: 0.25...0.75, using: &rng), y: .random(in: 0.25...0.75, using: &rng))
        meshSeed = rng.next()

        foregroundKind = .glyph
        glyphKind = .icon
        icon = LucideIcons.all.randomElement(using: &rng)!.name
        let background = backgroundSamples
        func worst(_ c: CGColor) -> Double { Palette.worstContrast(c, against: background) }
        let readable = Palette.colours.map(\.cgColor).filter { worst($0) >= Self.readableContrast }
        // When no preset reaches the target across the whole gradient, take the one that comes closest.
        iconColor = readable.randomElement(using: &rng) ?? Palette.colours.map(\.cgColor).max { worst($0) < worst($1) }!
        scale = .random(in: 0.45...0.7, using: &rng)
        offset = .zero
    }
}
