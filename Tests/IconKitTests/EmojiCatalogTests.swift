import Testing
@testable import IconKit

private let sample = """
# group: Smileys & Emotion
# subgroup: face-smiling
1F600                                                  ; fully-qualified     # 😀 E1.0 grinning face
263A FE0F                                              ; fully-qualified     # ☺️ E0.6 smiling face
263A                                                   ; unqualified         # ☺ E0.6 smiling face
# group: Component
1F3FB                                                  ; component           # 🏻 E1.0 light skin tone
# group: Travel & Places
1F680                                                  ; fully-qualified     # 🚀 E0.6 rocket
1FA85                                                  ; fully-qualified     # 🪅 E13.0 piñata
# group: Flags
1F1EF 1F1F5                                            ; fully-qualified     # 🇯🇵 E0.6 flag: Japan
"""

@Test func parsesFullyQualifiedEmojiByGroup() {
    let catalog = EmojiCatalog(parsing: sample)
    #expect(catalog.groups.map(\.name) == ["Smileys & Emotion", "Travel & Places", "Flags"])
    #expect(catalog.groups[0].emoji.map(\.name) == ["grinning face", "smiling face"])
    #expect(catalog.groups[1].emoji.first == .init(character: "🚀", name: "rocket"))
}

@Test func searchMatchesEveryWord() {
    let catalog = EmojiCatalog(parsing: sample)
    #expect(catalog.search("smiling").map(\.character) == ["☺️"])
    #expect(catalog.search("FACE grin").map(\.character) == ["😀"])
    #expect(catalog.search("").count == 5)
    #expect(catalog.search("japan").map(\.character) == ["🇯🇵"])  // names keep their capitals
    #expect(catalog.search("pinata").map(\.character) == ["🪅"])  // and their accents
}

@Test func bundledCatalogLoadsAndDropsUndrawableEmoji() {
    let catalog = EmojiCatalog.bundled
    #expect(catalog.groups.count == 9)  // the ten groups of emoji-test.txt minus Component
    #expect(catalog.search("rocket").map(\.character).contains("🚀"))
    let font = EmojiCatalog.emojiFont()
    // Multi-character emoji: a variation selector, a flag, a keycap and a joined family.
    for emoji in ["🚀", "❤️", "🇯🇵", "1️⃣", "👨‍👩‍👧"] { #expect(EmojiCatalog.isDrawable(emoji, font: font), "\(emoji)") }
    #expect(!EmojiCatalog.isDrawable("ab", font: font))
    #expect(!EmojiCatalog.isDrawable("\u{1FAFF}", font: font))  // no emoji assigned: falls back to another font
}
