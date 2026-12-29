import AppKit
import CoreText
import SwiftUI

public enum IconRenderError: LocalizedError, Equatable {
    case emptyForeground
    case unknownIcon(String)
    case contextCreationFailed

    public var errorDescription: String? {
        switch self {
        case .emptyForeground: "The icon's text or emoji has nothing visible to draw."
        case .unknownIcon(let name): "There's no icon named “\(name)”. Choose one from the icon picker."
        case .contextCreationFailed: "The icon couldn't be drawn."
        }
    }
}

/// Draws an `IconDocument` into icon bitmaps.
public enum IconRenderer {
    /// Canvas side in pixels, from the HIG app-icons specifications table (iOS, iPadOS, macOS: 1024x1024 px).
    public static let size = 1024

    // The Mac icon is drawn pre-shaped: a rounded body with padding and a shadow, ready to use as-is. The HIG
    // app-icons page says the system masks Mac icons itself and gives no body size, corner radius or shadow, so
    // these are iconify's own values.
    // An 864 px body with 80 px of transparent padding on each side.
    static let macBody = CGRect(x: 80, y: 80, width: 864, height: 864)
    /// The Mac body's side as a fraction of the canvas: offsets are fractions of this artwork square.
    public static let macArtworkFraction = macBody.width / CGFloat(size)
    /// A continuous-corner radius of 145 px starts the curve about 192 px from the edge with a 60 px diagonal inset.
    static let macCornerRadius: CGFloat = 145
    /// Black, 40 px blur, 5 px down; alpha 0.5 peaks near 30% just outside the body.
    static let macShadowBlur: CGFloat = 40
    static let macShadowOffset: CGFloat = 5
    static let macShadowAlpha: CGFloat = 0.5

    /// The 1024x1024 Mac icon: the artwork in a continuous-corner rounded body with transparent padding
    /// and a soft drop shadow.
    public static func macImage(_ doc: IconDocument) throws -> CGImage {
        let ctx = try makeContext(side: size, alpha: true)
        ctx.setShadow(offset: CGSize(width: 0, height: -macShadowOffset), blur: macShadowBlur,
                      color: CGColor(gray: 0, alpha: macShadowAlpha))
        // The layer makes the shadow follow the clipped body as a whole, not each drawing call inside it.
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.addPath(RoundedRectangle(cornerRadius: macCornerRadius, style: .continuous).path(in: macBody).cgPath)
        ctx.clip()
        ctx.translateBy(x: macBody.minX, y: macBody.minY)
        try drawArtwork(doc, in: ctx, side: macBody.width)
        ctx.endTransparencyLayer()
        return try image(from: ctx)
    }

    /// The full-bleed square artwork at `side` pixels, with no alpha channel, as iOS icons need.
    public static func squareImage(_ doc: IconDocument, side: Int) throws -> CGImage {
        let ctx = try makeContext(side: side, alpha: false)
        try drawArtwork(doc, in: ctx, side: CGFloat(side))
        return try image(from: ctx)
    }

    static func makeContext(side: Int, alpha: Bool) throws -> CGContext {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: (alpha ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)
        else { throw IconRenderError.contextCreationFailed }
        return ctx
    }

    static func image(from ctx: CGContext) throws -> CGImage {
        guard let image = ctx.makeImage() else { throw IconRenderError.contextCreationFailed }
        return image
    }

    /// Fills a `side`-pixel square from the origin with the background, then draws the foreground and its shadow.
    static func drawArtwork(_ doc: IconDocument, in ctx: CGContext, side: CGFloat) throws {
        let canvas = CGRect(x: 0, y: 0, width: side, height: side)
        drawBackground(doc, in: ctx, rect: canvas)

        let box = side * doc.scale
        // Model y grows downward; Core Graphics y grows upward.
        let center = CGPoint(x: side / 2 + doc.offset.x * side, y: side / 2 - doc.offset.y * side)
        let target = CGRect(x: center.x - box / 2, y: center.y - box / 2, width: box, height: box)

        ctx.saveGState()
        if doc.shadowEnabled && doc.shadowStrength > 0 {
            let s = CGFloat(doc.shadowStrength)
            ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.02 * s), blur: side * 0.06 * s,
                          color: CGColor(gray: 0, alpha: 0.6 * s))
        }
        switch doc.foregroundKind {
        case .glyph where doc.glyphKind == .emoji:
            try drawString(doc.emoji, font: boldSystemFont, color: nil, in: ctx, fitting: target)
        case .glyph:
            guard let icon = LucideIcons.icon(named: doc.icon) else { throw IconRenderError.unknownIcon(doc.icon) }
            try drawString(icon.character, font: LucideIcons.font, color: doc.iconColor, in: ctx, fitting: target)
        case .text:
            // Blank text, like no image, leaves the background alone, so a new text icon still previews and saves.
            guard !doc.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { break }
            try drawString(doc.text, font: boldSystemFont, color: doc.textColor, in: ctx, fitting: target)
        case .none:
            break  // the background alone
        case .image:
            // With no image chosen yet, the icon is the background alone, as for .none.
            guard let image = doc.image?.cgImage else { break }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: aspectFit(CGSize(width: image.width, height: image.height), in: target))
        }
        ctx.restoreGState()
    }

    static func drawBackground(_ doc: IconDocument, in ctx: CGContext, rect: CGRect) {
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [doc.backgroundColor, doc.gradientEndColor] as CFArray, locations: [0, 1])!
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.clip(to: rect)
        switch doc.backgroundStyle {
        case .solid:
            ctx.setFillColor(doc.backgroundColor)
            ctx.fill(rect)
        case .linear:
            // Run the gradient through the centre along the angle, far enough to cover the corners.
            let direction = IconDocument.linearDirection(degrees: doc.gradientAngle)
            let reach = rect.width / 2 * (abs(direction.dx) + abs(direction.dy))
            // The direction's y grows downward; Core Graphics y grows upward.
            let dx = direction.dx * reach, dy = -direction.dy * reach
            let mid = CGPoint(x: rect.midX, y: rect.midY)
            ctx.drawLinearGradient(gradient, start: CGPoint(x: mid.x - dx, y: mid.y - dy),
                                   end: CGPoint(x: mid.x + dx, y: mid.y + dy), options: [])
        case .radial:
            // Model y grows downward; Core Graphics y grows upward.
            let centre = CGPoint(x: rect.minX + doc.radialCenter.x * rect.width,
                                 y: rect.maxY - doc.radialCenter.y * rect.height)
            let radius = IconDocument.radialReach(centre: doc.radialCenter) * rect.width
            ctx.drawRadialGradient(gradient, startCenter: centre, startRadius: 0, endCenter: centre,
                                   endRadius: radius, options: [])
        case .mesh:
            ctx.interpolationQuality = .high
            ctx.draw(meshImage(doc), in: rect)
        }
    }

    /// The mesh gradient as a small smooth image: a 4x4 grid of points, each jittered inside its cell and
    /// coloured close to Colour 1 or Colour 2, blended with Gaussian weights. Every random value
    /// comes from `doc.meshSeed`, so a seed always gives the same mesh, at any export size.
    static func meshImage(_ doc: IconDocument) -> CGImage {
        let grid = 4, side = 128
        var rng = SplitMix64(seed: doc.meshSeed)
        // Colours come from the palette or the colour panel, which yield RGB, grey or CMYK colours; all convert to sRGB.
        func rgb(_ color: CGColor) -> [Double] { Array(Palette.srgb(color)!.prefix(3)) }
        let one = rgb(doc.backgroundColor), two = rgb(doc.gradientEndColor)
        let points: [(x: Double, y: Double, colour: [Double])] = (0..<grid * grid).map { index in
            let x = (Double(index % grid) + 0.1 + 0.8 * rng.unit()) / Double(grid)
            let y = (Double(index / grid) + 0.1 + 0.8 * rng.unit()) / Double(grid)
            // Lean each point towards one colour, so the blend reads as distinct regions, not one average.
            let t = rng.unit() < 0.5 ? 0.25 * rng.unit() : 0.75 + 0.25 * rng.unit()
            return (x, y, zip(one, two).map { $0 + ($1 - $0) * t })
        }
        let sigma2 = 2 * pow(0.35 / Double(grid), 2)
        var bytes = [UInt8](repeating: 255, count: side * side * 4)
        for py in 0..<side {
            for px in 0..<side {
                let u = (Double(px) + 0.5) / Double(side), v = (Double(py) + 0.5) / Double(side)
                var sum = [0.0, 0.0, 0.0], total = 0.0
                for p in points {
                    let w = exp(-((u - p.x) * (u - p.x) + (v - p.y) * (v - p.y)) / sigma2)
                    total += w
                    for k in 0..<3 { sum[k] += w * p.colour[k] }
                }
                // Rows are written top-down, matching the model's downward y.
                let i = (py * side + px) * 4
                for k in 0..<3 { bytes[i + k] = UInt8(max(0, min(255, (sum[k] / total * 255).rounded()))) }
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    static func boldSystemFont(size: CGFloat) -> CTFont { NSFont.systemFont(ofSize: size, weight: .bold) }

    /// Draws `string` scaled so its inked bounds fill `target` along the longer side, centred in it.
    static func drawString(_ string: String, font: (CGFloat) -> CTFont, color: CGColor?, in ctx: CGContext,
                           fitting target: CGRect) throws {
        func line(size: CGFloat) -> CTLine {
            var attrs: [NSAttributedString.Key: Any] = [.font: font(size)]
            if let color { attrs[NSAttributedString.Key(kCTForegroundColorAttributeName as String)] = color }
            return CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attrs))
        }
        ctx.textPosition = .zero  // image bounds are reported relative to the current text position
        let reference: CGFloat = 512
        let measured = inkBounds(of: line(size: reference), in: ctx)
        guard measured.width > 0, measured.height > 0 else { throw IconRenderError.emptyForeground }
        let factor = min(target.width / measured.width, target.height / measured.height)
        let final = line(size: reference * factor)
        let bounds = inkBounds(of: final, in: ctx)
        ctx.textPosition = CGPoint(x: target.midX - bounds.midX, y: target.midY - bounds.midY)
        CTLineDraw(final, ctx)
    }

    /// The bounds of the ink `line` draws, from its glyphs' outline paths. Core Text's image bounds can be
    /// larger than the outline (Lucide's are, by up to 100 px at 1024), which pushed icons off centre.
    /// Colour bitmap runs such as emoji have no outlines, so they use their run's image bounds; glyphs with
    /// no outline in other fonts, such as a space, draw nothing and are skipped.
    static func inkBounds(of line: CTLine, in ctx: CGContext) -> CGRect {
        var bounds = CGRect.null
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
            // Known limit: a bitmap's image bounds include its transparent margin, so emoji can sit a few px
            // off (4 px in "Hi 🚀" at 1024); measure the rendered bitmap's ink if that ever shows.
            if CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs) {
                bounds = bounds.union(CTRunGetImageBounds(run, ctx, CFRange(location: 0, length: 0)))
                continue
            }
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for (glyph, position) in zip(glyphs, positions) {
                guard let path = CTFontCreatePathForGlyph(font, glyph, nil) else { continue }
                bounds = bounds.union(path.boundingBoxOfPath.offsetBy(dx: position.x, dy: position.y))
            }
        }
        return bounds.isNull ? .zero : bounds
    }

    static func aspectFit(_ size: CGSize, in box: CGRect) -> CGRect {
        let factor = min(box.width / size.width, box.height / size.height)
        let w = size.width * factor, h = size.height * factor
        return CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
    }
}

/// A small seeded random number generator (SplitMix64), so the mesh layout depends only on its seed.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// A value in 0..<1.
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}
