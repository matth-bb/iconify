import CoreText
import Foundation

/// The Lucide icon set (lucide-static 1.94.0, ISC licence; see Resources/LICENSE-lucide.txt), drawn from its icon font.
public enum LucideIcons {
    public struct Icon: Hashable, Sendable {
        /// The first of the icon's names, alphabetically.
        public let name: String
        /// Every name the icon goes by; some names are aliases for the same glyph.
        public let names: [String]
        /// The font character that draws it.
        public let character: String
    }

    /// One entry per glyph the font draws, sorted by name. codepoints.json also lists 19 brand logos
    /// whose glyphs the 1.94.0 font no longer has; those are left out rather than drawn as boxes.
    public static let all: [Icon] = {
        let font = LucideIcons.font(size: 24)
        guard let url = Bundle.module.url(forResource: "lucide-codepoints", withExtension: "json", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let codepoints = try? JSONDecoder().decode([String: UInt32].self, from: data)
        else { fatalError("lucide-codepoints.json is missing or unreadable in the IconKit resource bundle") }
        return Dictionary(grouping: codepoints.keys, by: { codepoints[$0]! })
            .compactMap { codepoint, names -> Icon? in
                guard let scalar = Unicode.Scalar(codepoint), hasGlyph(String(Character(scalar)), in: font) else { return nil }
                let names = names.sorted()
                return Icon(name: names[0], names: names, character: String(Character(scalar)))
            }
            .sorted { $0.name < $1.name }
    }()

    private static let byName: [String: Icon] = Dictionary(
        all.flatMap { icon in icon.names.map { ($0, icon) } }, uniquingKeysWith: { first, _ in first })

    public static func icon(named name: String) -> Icon? { byName[name] }

    /// Icons with every word of `query` in one of their names, ignoring case and accents, in name order.
    public static func search(_ query: String) -> [Icon] {
        all.filter { matchesEveryWord(of: query, in: $0.names) }
    }

    /// The bundled font, parsed once. Fonts are built from it rather than registered and looked up by name, so a
    /// Lucide font the user has installed can neither clash with nor replace the bundled one. Sharing it across
    /// threads is safe: Core Text functions may be called from several threads at once as long as nothing shared is
    /// mutated (Core Text Programming Guide, "Core Text Overview"), and a font descriptor can't be mutated.
    // nonisolated(unsafe): the SDK doesn't mark CTFontDescriptor Sendable; the guide quoted above is why it's safe.
    nonisolated(unsafe) private static let descriptor: CTFontDescriptor = {
        guard let url = Bundle.module.url(forResource: "lucide", withExtension: "ttf", subdirectory: "Resources"),
              let data = try? Data(contentsOf: url),
              let descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData)
        else { fatalError("lucide.ttf is missing or unreadable in the IconKit resource bundle") }
        return descriptor
    }()

    static func hasGlyph(_ character: String, in font: CTFont) -> Bool {
        var chars = Array(character.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        return CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count) && glyphs[0] != 0
    }

    /// The Lucide icon font at `size` points.
    public static func font(size: CGFloat) -> CTFont {
        CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }
}
