import AppKit
import IconKit
import Observation
import SwiftUI

/// The document colour a bar edits. Background is one field under every style, labelled "Colour" for Solid and
/// "Colour 1" for gradients, so the colour panel keeps editing it when the style changes.
enum ColourField: Hashable {
    case background, gradientEnd, icon, text

    /// Only the icon and text may be see-through; backgrounds stay opaque because the iOS icons have no alpha channel.
    var allowsAlpha: Bool { self == .icon || self == .text }
}

/// Routes the shared system colour panel to whichever swatch was clicked last.
@MainActor @Observable
final class ColourPanelTarget: NSObject {
    static let shared = ColourPanelTarget()

    /// The swatch the panel is editing and the colour it writes to; nil once the panel closes or editing stops.
    private var editing: (field: ColourField, selection: Binding<CGColor>)?
    /// The field whose swatch is shown with a ring.
    var active: ColourField? { editing?.field }

    override private init() {
        super.init()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: NSColorPanel.shared,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.editing = nil }
        }
    }

    func edit(_ field: ColourField, _ selection: Binding<CGColor>) {
        editing = (field, selection)
        let panel = NSColorPanel.shared
        panel.showsAlpha = field.allowsAlpha
        panel.isContinuous = true
        panel.color = NSColor(cgColor: selection.wrappedValue) ?? .white
        panel.setTarget(self)
        panel.setAction(#selector(colourChanged(_:)))
        panel.orderFront(nil)
    }

    /// Stops editing when the active field is no longer `shown`, so the panel never writes to a removed swatch.
    func stop(keeping shown: Set<ColourField>) {
        if let field = active, !shown.contains(field) { editing = nil }
    }

    /// Keeps the panel in step when the active swatch's colour changes elsewhere, such as Swap colours.
    func follow(_ field: ColourField, _ colour: CGColor) {
        guard field == active, colour != NSColorPanel.shared.color.cgColor else { return }
        NSColorPanel.shared.color = NSColor(cgColor: colour) ?? .white
    }

    @objc private func colourChanged(_ panel: NSColorPanel) {
        guard let editing else { return }
        var colour = panel.color.cgColor
        if !editing.field.allowsAlpha { colour = colour.copy(alpha: 1) ?? colour }
        editing.selection.wrappedValue = colour
    }
}

/// A colour bar as wide as its section. Clicking inside the bar, and only there, opens a dropdown of the preset
/// palette, with More Colours… for the system colour panel.
struct Swatch: View {
    let title: String
    let field: ColourField
    @Binding var selection: CGColor
    private var panel: ColourPanelTarget { .shared }
    @State private var choosing = false

    var body: some View {
        Button { choosing = true } label: {
            let bar = RoundedRectangle(cornerRadius: 6, style: .continuous)
            bar.fill(.background)  // an opaque base, so a translucent colour shows its real opacity
                .overlay(bar.fill(Color(cgColor: selection)))
                .overlay(bar.strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                .frame(maxWidth: .infinity)
                .frame(height: 22)
                .overlay {  // drawn outside the frame so it doesn't change the row height
                    if panel.active == field {
                        RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.tint, lineWidth: 2).padding(-3)
                    }
                }
                .contentShape(bar)
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityValue(NSColor(cgColor: selection)?.accessibilityName ?? "")
        .onChange(of: selection) { panel.follow(field, selection) }
        // To the bar's right, into the preview, which always has room; below it, a short bar near the screen's
        // left edge pushed the popover off screen.
        .popover(isPresented: $choosing, arrowEdge: .trailing) { presets }
    }

    /// The palette as a grid of circles, the current one ringed, then the way to the system colour panel.
    private var presets: some View {
        let current = Palette.index(of: selection)
        return VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(22), spacing: 8), count: 8), spacing: 8) {
                ForEach(Palette.colours.indices, id: \.self) { i in
                    Button {
                        selection = Palette.colours[i].cgColor
                        choosing = false
                    } label: {
                        Circle().fill(Color(cgColor: Palette.colours[i].cgColor))
                            .overlay(Circle().strokeBorder(.secondary.opacity(0.4), lineWidth: 1))
                            .overlay { if i == current { Circle().strokeBorder(.tint, lineWidth: 2).padding(-3) } }
                            .frame(width: 22, height: 22)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(Palette.colours[i].name)
                    .accessibilityLabel(Palette.colours[i].name)
                    .accessibilityAddTraits(i == current ? .isSelected : [])
                }
            }
            Divider()
            MoreColoursRow {
                choosing = false
                // After the popover has gone, so closing it can't take the colour panel's place in front.
                DispatchQueue.main.async { panel.edit(field, $selection) }
            }
        }
        .padding(12)
    }
}

/// The dropdown's last row. It owns its hover state, so each popover starts unhighlighted even when the last one
/// closed with the pointer still over the row.
private struct MoreColoursRow: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            // The whole row is the click target, not only the words, and highlights like a menu item on hover.
            Text("More Colours…")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(hovering ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .onHover { hovering = $0 }
        .padding(.horizontal, -6)  // keeps the words in line with the swatches above
    }
}
