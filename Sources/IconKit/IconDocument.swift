import CoreGraphics

/// Everything the user can edit about one icon.
public struct IconDocument {
    public enum BackgroundStyle: Sendable {
        case solid, linear, radial, mesh
    }

    public enum ForegroundKind: Sendable {
        case none, glyph, text, image
    }

    /// Which glyph the `.glyph` foreground draws; the document keeps both choices.
    public enum GlyphKind: Sendable {
        case emoji, icon
    }

    /// Names the exported folder. A new document starts blank, so the user names it before saving.
    public var name: String = ""

    public var backgroundStyle: BackgroundStyle = .linear
    /// The solid colour, or the gradient's Colour 1.
    public var backgroundColor: CGColor = CGColor(srgbRed: 0.27, green: 0.55, blue: 1.0, alpha: 1)
    public var gradientEndColor: CGColor = CGColor(srgbRed: 0.55, green: 0.24, blue: 0.95, alpha: 1)
    /// Direction the linear gradient runs, in degrees: 0 is left to right, 90 is top to bottom.
    public var gradientAngle: Double = 90
    /// Where the radial gradient's Colour 1 sits, as a fraction of the artwork square; y grows downward.
    public var radialCenter = CGPoint(x: 0.5, y: 0.5)
    /// Seeds the mesh gradient's random layout; the same seed always draws the same mesh.
    public var meshSeed: UInt64 = 1

    public var foregroundKind: ForegroundKind = .glyph
    /// Whether the chosen kind draws over the background; None draws the background alone. Image counts even
    /// before an image is chosen, so its size and position can be set first.
    public var hasForeground: Bool { foregroundKind != .none }
    public var glyphKind: GlyphKind = .icon
    public var emoji: String = "🚀"
    /// A Lucide icon name; see `LucideIcons`.
    public var icon: String = "rocket"
    public var iconColor: CGColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    public var text: String = "Ab"
    public var textColor: CGColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    public var image: ForegroundImage?
    /// Size of the foreground's longest side as a fraction of the icon's artwork square.
    public var scale: Double = 0.6
    /// Offset of the foreground's centre from the artwork centre, as a fraction of the artwork square; y grows downward.
    public var offset: CGPoint = .zero
    /// The furthest the foreground's offset goes from the centre on each axis.
    public static let offsetLimit: CGFloat = 0.5

    /// `offset` kept within ±`offsetLimit` on each axis.
    public static func clampedOffset(_ offset: CGPoint) -> CGPoint {
        CGPoint(x: min(max(offset.x, -offsetLimit), offsetLimit), y: min(max(offset.y, -offsetLimit), offsetLimit))
    }

    public var shadowEnabled: Bool = true
    /// 0 is no shadow, 1 is the strongest.
    public var shadowStrength: Double = 0.5

    public init() {}
}

extension IconDocument {
    /// The unit direction a linear gradient runs from Colour 1 towards Colour 2, with y growing downward:
    /// 0° points right and 90° points down. The renderer and the angle dial both use it.
    public static func linearDirection(degrees: Double) -> CGVector {
        let radians = degrees * .pi / 180
        return CGVector(dx: cos(radians), dy: sin(radians))
    }

    /// `degrees` pulled onto the nearest of 0°, 90°, 180° and 270° when it is within 4° of it, so a dragged
    /// angle sticks gently to the four directions. Given an angle in 0...360, the result stays in 0..<360.
    public static func snappedLinearAngle(_ degrees: Double) -> Double {
        let nearest = (degrees / 90).rounded() * 90
        guard abs(degrees - nearest) <= 4 else { return degrees }
        return nearest.truncatingRemainder(dividingBy: 360)
    }

    /// The angle, in 0..<360 degrees, whose direction points along (dx, dy), with y growing downward.
    public static func linearAngle(dx: Double, dy: Double) -> Double {
        let degrees = atan2(dy, dx) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// How far a radial gradient centred at `centre` (a fraction of the square) reaches, as a fraction of the
    /// square's side: to its farthest corner, so Colour 2 fills the rest. The renderer and the centre pad use it.
    public static func radialReach(centre: CGPoint) -> Double {
        [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1)]
            .map { hypot($0.x - centre.x, $0.y - centre.y) }.max()!
    }
}
