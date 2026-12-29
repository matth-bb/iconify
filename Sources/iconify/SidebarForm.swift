import IconKit
import SwiftUI

/// The editing controls shown in the sidebar.
struct SidebarForm: View {
    @Binding var doc: IconDocument
    @Binding var errorMessage: String?
    @Binding var nameError: NameErrorVisibility
    var nameFocused: FocusState<Bool>.Binding
    @State private var choosingImage = false
    @State private var pickingGlyph = false
    @FocusState private var textFocused: Bool
    private let limit = IconDocument.offsetLimit

    private typealias Bar = (field: ColourField, title: String, selection: Binding<CGColor>)

    /// The background's colour bars: one for Solid, else the two gradient colours, top then bottom.
    private var backgroundSwatches: [Bar] {
        doc.backgroundStyle == .solid ? [(.background, "Colour", $doc.backgroundColor)]
            : [(.background, "Colour 1", $doc.backgroundColor), (.gradientEnd, "Colour 2", $doc.gradientEndColor)]
    }

    /// The foreground's colour bar, for an icon or text; emoji, images and None have none.
    private var foregroundSwatch: Bar? {
        switch doc.foregroundKind {
        case .glyph where doc.glyphKind == .icon: (.icon, "Icon colour", $doc.iconColor)
        case .text: (.text, "Text colour", $doc.textColor)
        default: nil
        }
    }

    /// The fields whose bars are on show; `body` draws exactly these, so the colour panel can tell when one goes.
    private var shownSwatches: Set<ColourField> {
        Set(backgroundSwatches.map(\.field) + [foregroundSwatch?.field].compactMap { $0 })
    }
    var body: some View {
        Form {
            Section {
                TextField("Name", text: $doc.name, prompt: Text("Icon name"))
                    .focused(nameFocused)
                    .onChange(of: nameFocused.wrappedValue) { was, now in if was && !now { nameError.fieldLostFocus() } }
                // The message is deliberately generic, and waits until the user leaves the field or tries to save.
                if nameError.shows(for: doc) {
                    Text(IconExportError.invalidName.localizedDescription).font(.caption).foregroundStyle(.red)
                }
            }

            // Controls go without captions; each keeps its name as a tooltip and for VoiceOver.
            Section("Background") {
                Picker("Style", selection: $doc.backgroundStyle) {
                    Text("Solid").tag(IconDocument.BackgroundStyle.solid)
                    Text("Linear").tag(IconDocument.BackgroundStyle.linear)
                    Text("Radial").tag(IconDocument.BackgroundStyle.radial)
                    Text("Mesh").tag(IconDocument.BackgroundStyle.mesh)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                // Opaque only: the iOS icons have no alpha channel. The colours stack in the left column, Colour 1
                // over Swap over Colour 2; the type's control has the right column, kept for Solid too so the bars
                // don't change width between types.
                HStack(spacing: 12) {
                    VStack(spacing: 8) {
                        let bars = backgroundSwatches.map {
                            Swatch(title: $0.title, field: $0.field, selection: $0.selection)
                        }
                        bars[0]
                        if bars.count == 2 {
                            Button {
                                (doc.backgroundColor, doc.gradientEndColor) = (doc.gradientEndColor, doc.backgroundColor)
                            } label: {
                                Label("Swap", systemImage: "arrow.up.arrow.down")
                            }
                            .controlSize(.small)
                            .help("Swap colours")
                            .accessibilityLabel("Swap colours")
                            bars[1]
                        }
                    }
                    backgroundControl
                        .frame(width: backgroundControlWidth)
                }
            }

            Section("Icon") {
                Picker("Type", selection: $doc.foregroundKind) {
                    Text("None").tag(IconDocument.ForegroundKind.none)
                    Text("Icon").tag(IconDocument.ForegroundKind.glyph)
                    Text("Text").tag(IconDocument.ForegroundKind.text)
                    Text("Image").tag(IconDocument.ForegroundKind.image)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                // None draws the background alone, so the foreground's own controls go away.
                if doc.hasForeground {
                    HStack(spacing: 0) {
                        cell { foreground }
                        cell {
                            // The pad works in 0...1 with its centre at 0.5; the offset spans ±offsetLimit.
                            PointPad(point: Binding(get: { CGPoint(x: doc.offset.x / (2 * limit) + 0.5,
                                                                   y: doc.offset.y / (2 * limit) + 0.5) },
                                                    set: { doc.offset = CGPoint(x: ($0.x - 0.5) * 2 * limit,
                                                                                y: ($0.y - 0.5) * 2 * limit) }),
                                     name: "Icon position",
                                     describe: { String(format: "%+.0f percent", ($0 - 0.5) * 2 * limit * 100) }) {
                                ZStack {
                                    Color.secondary.opacity(0.08)
                                    Rectangle().fill(.secondary.opacity(0.25)).frame(width: 1)
                                    Rectangle().fill(.secondary.opacity(0.25)).frame(height: 1)
                                }
                            }
                        }
                    }
                    if let bar = foregroundSwatch {
                        Swatch(title: bar.title, field: bar.field, selection: bar.selection)
                    }
                    PercentSlider("Size", value: $doc.scale, in: 0.1...1) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(.secondary)
                            .help("Size").accessibilityHidden(true)
                    }
                    PercentSlider("Shadow strength", value: $doc.shadowStrength, in: 0...1, enabled: doc.shadowEnabled) {
                        Toggle(isOn: $doc.shadowEnabled) { Label("Shadow", systemImage: "square.2.layers.3d.bottom.filled") }
                            .toggleStyle(.button)
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .foregroundStyle(doc.shadowEnabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                            .help(doc.shadowEnabled ? "Turn the shadow off" : "Turn the shadow on")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)  // let the sidebar's own material show through
        .fileImporter(isPresented: $choosingImage, allowedContentTypes: [.image]) { result in
            do {
                doc.image = try ForegroundImage.load(from: result.get())
            } catch {
                errorMessage = "Couldn't open the image: \(error.localizedDescription)"
            }
        }
        // Overrides the Save labels the window sets for its own folder picker.
        .fileDialogMessage("Choose an image for the icon")
        .fileDialogConfirmationLabel("Choose")
        // Stop the colour panel when its swatch leaves the form. Not on a swatch's own onDisappear, which can
        // also fire when its row merely scrolls out of view.
        .onChange(of: shownSwatches) { ColourPanelTarget.shared.stop(keeping: shownSwatches) }
        .onDisappear { ColourPanelTarget.shared.stop(keeping: []) }
    }

    /// One slot in a row of controls, sharing the row's width equally with any others, at the pad's height.
    private func cell(@ViewBuilder _ content: () -> some View) -> some View {
        content().frame(maxWidth: .infinity, minHeight: pointControlSide)
    }

    /// The background's right column: the centre pad plus its reset icon past the corner.
    private let backgroundControlWidth = pointControlSide + 22  // 22: the reset icon past the pad's corner

    /// The background type's own control: the angle dial, the centre pad, or Regenerate for a mesh.
    @ViewBuilder private var backgroundControl: some View {
        switch doc.backgroundStyle {
        case .solid: Color.clear.frame(height: 1)  // holds the right column open, so the bar keeps its width
        case .linear:
            AngleDial(degrees: $doc.gradientAngle)
        case .radial:
            PointPad(point: $doc.radialCenter, name: "Gradient centre",
                     describe: { "\(Int(($0 * 100).rounded())) percent" }) {
                RadialGradient(colors: [Color(cgColor: doc.backgroundColor), Color(cgColor: doc.gradientEndColor)],
                               center: UnitPoint(x: doc.radialCenter.x, y: doc.radialCenter.y), startRadius: 0,
                               endRadius: IconDocument.radialReach(centre: doc.radialCenter) * pointPadSide)
                    .opacity(0.6)
            }
        case .mesh:
            Button { doc.meshSeed = .random(in: .min ... .max) } label: {
                VStack(spacing: 4) {
                    Image(systemName: "shuffle").font(.title3)
                    Text("Regenerate").font(.caption)
                }
                .padding(.vertical, 4)
            }
            .help("Regenerate the mesh")
        }
    }

    /// The foreground's own control: the glyph (opening the picker), the text field, or the image.
    @ViewBuilder private var foreground: some View {
        switch doc.foregroundKind {
        case .none:
            EmptyView()
        case .glyph:
            Button { pickingGlyph = true } label: {
                Group {
                    if doc.glyphKind == .icon, let icon = LucideIcons.icon(named: doc.icon) {
                        Text(icon.character).font(Font(LucideIcons.font(size: 40))).foregroundStyle(.tint)
                    } else {
                        Text(doc.emoji).font(.system(size: 40))
                    }
                }
                // A tile with a chevron, so it reads as something to click.
                .tile()
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        .padding(6)
                }
            }
            .buttonStyle(.plain)
            .help(doc.glyphKind == .icon ? "Icon: \(doc.icon)" : "Emoji")
            .accessibilityLabel("Choose icon or emoji")
            .popover(isPresented: $pickingGlyph, arrowEdge: .trailing) { GlyphPicker(doc: $doc) }
        case .text:
            // The same tile as the icon selector, so the row keeps its shape across modes.
            TextField("Text", text: $doc.text, prompt: Text("Text"))
                .labelsHidden()
                .textFieldStyle(.plain)
                .font(.title2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
                .focused($textFocused)
                .tile(editing: textFocused)
                // The field is only a line tall; a click anywhere on its tile puts the cursor in it.
                .onTapGesture { textFocused = true }
        case .image:
            VStack(spacing: 6) {
                Text(doc.image?.name ?? "No image").foregroundStyle(.secondary).lineLimit(1)
                Button("Choose…") { choosingImage = true }
            }
        }
    }
}


/// A slider with a small leading control or symbol in place of a label, and its value as a percentage in a
/// quiet, fixed-width column so sliders line up.
private struct PercentSlider<Leading: View>: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    /// Greys out the slider and its value only, so a leading toggle can still switch it back on.
    var enabled = true
    @ViewBuilder let leading: Leading

    init(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, enabled: Bool = true,
         @ViewBuilder leading: () -> Leading) {
        self.title = title
        _value = value
        self.range = range
        self.enabled = enabled
        self.leading = leading()
    }

    var body: some View {
        HStack(spacing: 8) {
            leading.frame(width: 24)
            Group {
                Slider(value: $value, in: range) { Text(title) }
                    .labelsHidden()
                Text(String(format: "%.0f%%", value * 100))
                    .font(.callout).monospacedDigit().foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }
            .disabled(!enabled)
        }
    }
}

private extension View {
    /// The filled tile the foreground's own control sits in: the icon selector or the text field. While text is
    /// being edited it takes the standard text background, so the selection highlight shows up against it.
    func tile(editing: Bool = false) -> some View {
        frame(maxWidth: .infinity, minHeight: pointPadSide)
            .background(editing ? AnyShapeStyle(Color(nsColor: .textBackgroundColor)) : AnyShapeStyle(.fill.tertiary),
                        in: .rect(cornerRadius: 8))
            .contentShape(.rect(cornerRadius: 8))
    }
}
