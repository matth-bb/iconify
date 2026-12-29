import IconKit
import SwiftUI

/// A searchable emoji grid with a tab per Unicode category.
struct EmojiPicker: View {
    @Binding var selection: String
    @State private var query = ""
    @State private var group = EmojiCatalog.bundled.groups[0].name

    private var shown: [EmojiCatalog.Emoji] {
        let catalog = EmojiCatalog.bundled
        if !query.isEmpty { return catalog.search(query) }
        return catalog.groups.first { $0.name == group }?.emoji ?? []
    }

    var body: some View {
        VStack(spacing: 10) {
            TextField("Search emoji", text: $query)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
            Picker("Category", selection: $group) {
                ForEach(EmojiCatalog.bundled.groups) { g in
                    Text(g.emoji[0].character).tag(g.name).accessibilityLabel(g.name).help(g.name)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(!query.isEmpty)
            GlyphGrid(items: shown, id: \.character, isSelected: { $0.character == selection },
                      label: { $0.name }) { emoji in
                Text(emoji.character).font(.system(size: 26))
            } choose: { selection = $0.character }
        }
    }
}

/// A searchable grid of Lucide icons. Their colour is set in the sidebar, outside the popover, because
/// the system colour panel is a separate window and clicking it would close the popover.
struct IconPicker: View {
    @Binding var selection: String
    @State private var query = ""

    var body: some View {
        VStack(spacing: 10) {
            TextField("Search icons", text: $query)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.center)
            GlyphGrid(items: LucideIcons.search(query), id: \.character, isSelected: { $0.names.contains(selection) },
                      label: { $0.name }) { icon in
                Text(icon.character).font(Font(LucideIcons.font(size: 22)))
            } choose: { selection = $0.name }
        }
    }
}

/// The foreground picker: Lucide icons and emoji on two tabs. The tab is the document's glyph kind.
struct GlyphPicker: View {
    @Binding var doc: IconDocument

    var body: some View {
        VStack(spacing: 12) {
            Picker("Kind", selection: $doc.glyphKind) {
                Text("Icons").tag(IconDocument.GlyphKind.icon)
                Text("Emoji").tag(IconDocument.GlyphKind.emoji)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            switch doc.glyphKind {
            case .icon: IconPicker(selection: $doc.icon)
            case .emoji: EmojiPicker(selection: $doc.emoji)
            }
        }
        .padding(GlyphGridLayout.popoverPadding)
        .frame(width: GlyphGridLayout.popoverWidth, height: 460)
    }
}

/// The picker grid's size, so the popover width follows the grid instead of a hand-added number.
enum GlyphGridLayout {
    static let columns = 8
    static let cell: CGFloat = 40
    static let spacing: CGFloat = 4
    static let gridWidth = CGFloat(columns) * cell + CGFloat(columns - 1) * spacing
    static let gridColumns = Array(repeating: GridItem(.fixed(cell), spacing: spacing), count: columns)
    /// Room on each side of the grid for an overlay scroller, so it never covers the last column.
    static let scrollerMargin: CGFloat = 16
    static let popoverPadding: CGFloat = 14
    static let popoverWidth = gridWidth + 2 * (scrollerMargin + popoverPadding)
}

/// A scrolling grid of glyph buttons that highlights the chosen one; shared by the emoji and icon pickers.
struct GlyphGrid<Item, ID: Hashable, Cell: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    let isSelected: (Item) -> Bool
    let label: (Item) -> String
    @ViewBuilder let cell: (Item) -> Cell
    let choose: (Item) -> Void

    var body: some View {
        if items.isEmpty {
            ContentUnavailableView.search
        } else {
            ScrollView {
                // Fixed columns, centred in the scroll view with room either side for an overlay scroller.
                LazyVGrid(columns: GlyphGridLayout.gridColumns, spacing: GlyphGridLayout.spacing) {
                    ForEach(items, id: id) { item in
                        Button { choose(item) } label: {
                            cell(item)
                                .frame(width: GlyphGridLayout.cell, height: GlyphGridLayout.cell)
                                .background(isSelected(item) ? Color.accentColor.opacity(0.25) : .clear,
                                            in: .rect(cornerRadius: 8))
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help(label(item))
                        .accessibilityLabel(label(item))
                    }
                }
            }
        }
    }
}
