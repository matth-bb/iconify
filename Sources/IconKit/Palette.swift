import CoreGraphics
import Foundation

/// The preset colours every colour bar offers, and Randomise draws from: bright hues that suit icons, plus
/// white, two greys and near-black. These are this app's own picks, not Apple's system colour values.
public enum Palette {
    public struct Colour: Sendable {
        public let name: String
        public let cgColor: CGColor
    }

    public static let colours: [Colour] = [
        ("White", 1, 1, 1), ("Light grey", 0.85, 0.85, 0.87), ("Grey", 0.56, 0.56, 0.58), ("Near-black", 0.11, 0.11, 0.12),
        ("Red", 1, 0.23, 0.19), ("Orange", 1, 0.58, 0), ("Yellow", 1, 0.8, 0), ("Green", 0.2, 0.78, 0.35),
        ("Mint", 0, 0.78, 0.75), ("Cyan", 0.2, 0.68, 0.9), ("Blue", 0, 0.48, 1), ("Indigo", 0.35, 0.34, 0.84),
        ("Purple", 0.69, 0.32, 0.87), ("Pink", 1, 0.18, 0.33), ("Brown", 0.64, 0.52, 0.37), ("Teal", 0.19, 0.69, 0.78),
    ].map { Colour(name: $0.0, cgColor: CGColor(srgbRed: $0.1, green: $0.2, blue: $0.3, alpha: 1)) }

    /// The preset that `color` is, within a rounding error, or nil for a custom colour.
    public static func index(of color: CGColor) -> Int? {
        guard let c = srgb(color) else { return nil }
        return colours.firstIndex { p in
            let q = srgb(p.cgColor)!
            return zip(c, q).allSatisfy { abs($0 - $1) < 0.005 }
        }
    }

    /// The WCAG contrast ratio between two colours, from 1 (the same) to 21 (black on white); alpha is ignored.
    public static func contrast(_ a: CGColor, _ b: CGColor) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// The lowest contrast `color` has against any of `colours`: how readable it is on the worst of them.
    static func worstContrast(_ color: CGColor, against colours: [CGColor]) -> Double {
        colours.map { contrast(color, $0) }.min()!
    }

    /// `a` mixed towards `b` by `t` (0 is `a`, 1 is `b`), component by component in sRGB, opaque.
    static func blend(_ a: CGColor, _ b: CGColor, _ t: Double) -> CGColor {
        let x = srgb(a)!, y = srgb(b)!
        func mix(_ i: Int) -> Double { x[i] + (y[i] - x[i]) * t }
        return CGColor(srgbRed: mix(0), green: mix(1), blue: mix(2), alpha: 1)
    }

    /// The red, green, blue and alpha of `color` in sRGB, or nil if it can't be converted.
    static func srgb(_ color: CGColor) -> [Double]? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = color.converted(to: space, intent: .defaultIntent, options: nil)?.components, c.count == 4
        else { return nil }
        return c.map(Double.init)
    }

    /// WCAG relative luminance of an sRGB colour.
    static func luminance(_ color: CGColor) -> Double {
        let c = srgb(color) ?? [0, 0, 0, 1]
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c[0]) + 0.7152 * linear(c[1]) + 0.0722 * linear(c[2])
    }
}
