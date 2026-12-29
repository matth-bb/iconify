import CoreText
import Foundation

/// The emoji iconify offers, read from Unicode's `emoji-test.txt` (Emoji 18.0, bundled in Resources).
public struct EmojiCatalog: Sendable {
    public struct Emoji: Hashable, Sendable {
        public let character: String
        public let name: String
    }

    public struct Group: Identifiable, Sendable {
        public let name: String
        public let emoji: [Emoji]
        public var id: String { name }
    }

    public let groups: [Group]

    /// The bundled catalog, limited to emoji this Mac can draw.
    public static let bundled: EmojiCatalog = {
        guard let url = Bundle.module.url(forResource: "emoji-test", withExtension: "txt", subdirectory: "Resources"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { fatalError("emoji-test.txt is missing from the IconKit resource bundle") }
        let font = emojiFont()
        return EmojiCatalog(parsing: text, keeping: { isDrawable($0, font: font) })
    }()

    /// Reads the fully-qualified emoji of each group, skipping the skin-tone and hair "Component" group.
    init(parsing text: String, keeping keep: (String) -> Bool = { _ in true }) {
        var groups: [Group] = []
        var name: String?
        var emoji: [Emoji] = []
        func flush() {
            if let name, !emoji.isEmpty, name != "Component" { groups.append(Group(name: name, emoji: emoji)) }
            emoji = []
        }
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            if line.hasPrefix("# group: ") {
                flush()
                name = String(line.dropFirst("# group: ".count))
            } else if line.contains("; fully-qualified"), let hash = line.firstIndex(of: "#") {
                // "1F600 ; fully-qualified # 😀 E1.0 grinning face" → character, then version, then name.
                let parts = line[line.index(after: hash)...].split(separator: " ", maxSplits: 2)
                guard parts.count == 3 else { continue }
                let character = String(parts[0])
                if keep(character) { emoji.append(Emoji(character: character, name: String(parts[2]))) }
            }
        }
        flush()
        self.groups = groups
    }

    /// Emoji whose name contains every word of `query`, ignoring case and accents, in catalog order.
    public func search(_ query: String) -> [Emoji] {
        groups.flatMap(\.emoji).filter { matchesEveryWord(of: query, in: [$0.name]) }
    }

    static func emojiFont() -> CTFont { CTFontCreateWithName("AppleColorEmoji" as CFString, 20, nil) }

    /// True when the system emoji font itself draws `character` as one glyph. Emoji newer than the font
    /// come out as several glyphs, or fall back to another font such as the missing-character box.
    static func isDrawable(_ character: String, font: CTFont) -> Bool {
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(string: character, attributes: [.init(kCTFontAttributeName as String): font]))
        guard let runs = CTLineGetGlyphRuns(line) as? [CTRun], runs.count == 1,
              CTRunGetGlyphCount(runs[0]) == 1 else { return false }
        let attributes = CTRunGetAttributes(runs[0]) as NSDictionary
        guard let runFont = attributes[kCTFontAttributeName as String] as CFTypeRef?,
              CFGetTypeID(runFont) == CTFontGetTypeID(),
              CTFontCopyPostScriptName(runFont as! CTFont) as String == "AppleColorEmoji" else { return false }
        var glyph = CGGlyph()
        CTRunGetGlyphs(runs[0], CFRange(location: 0, length: 1), &glyph)
        return glyph != 0
    }
}

/// True when every space-separated word of `query` appears in one of `names`, ignoring case and accents.
/// Shared by the emoji and icon searches.
func matchesEveryWord(of query: String, in names: [String]) -> Bool {
    query.split(separator: " ").allSatisfy { word in names.contains { $0.localizedStandardContains(word) } }
}
