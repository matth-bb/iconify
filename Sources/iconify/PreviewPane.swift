import IconKit
import SwiftUI

/// The Mac icon exactly as the Mac file will be written, drawn by the same renderer that saves it.
struct PreviewPane: View {
    @Binding var doc: IconDocument
    let preview: Result<CGImage, Error>
    /// The preview's width on screen, which turns a drag in points into an offset.
    @State private var side: CGFloat = 0
    /// The drag under way: the offset it began from and which centre lines it is snapped to.
    // Known limit: cleared in onEnded only, so a cancelled drag would leave it set; move to @GestureState if
    // drags ever get cancelled in practice (nothing in this app cancels them).
    @State private var dragging: (start: CGPoint, snappedX: Bool, snappedY: Bool)?

    var body: some View {
        Group {
            switch preview {
            case .success(let image):
                Image(image, scale: 1, label: Text("Mac icon preview"))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(1, contentMode: .fit)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { side = $0 }
                    .overlay {
                        CentreGuides(side: side, vertical: dragging?.snappedX == true,
                                     horizontal: dragging?.snappedY == true)
                    }
                    // Under None the preview is inert: no drag gesture, no keyboard focus.
                    .gesture(drag, isEnabled: doc.hasForeground)
                    .focusable(doc.hasForeground)
                    .focusEffectDisabled()
                    .onKeyPress(keys: arrowKeys, action: nudge)
                    .help(doc.hasForeground ? "Drag to move the icon; hold Shift to keep to one direction" : "")
                    .frame(maxWidth: 520)
                    .padding(40)
            case .failure(let error):
                ContentUnavailableView("Nothing to preview", systemImage: "exclamationmark.triangle",
                                       description: Text(error.localizedDescription))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A soft tinted canvas; it shows through the icon's transparent padding and corners.
        .background {
            LinearGradient(colors: [Color.theme.opacity(0.24), Color.theme.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(.background)
                .backgroundExtensionEffect()
                .ignoresSafeArea()
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let start = dragging?.start ?? doc.offset
                let result = PreviewDrag.offset(from: start, translation: value.translation, previewSide: side,
                                                lockAxis: NSEvent.modifierFlags.contains(.shift))
                dragging = (start, result.snappedX, result.snappedY)
                doc.offset = result.offset
            }
            .onEnded { _ in dragging = nil }
    }

    /// Arrow keys move the foreground by 1% of the artwork, or 10% with Shift.
    private func nudge(_ press: KeyPress) -> KeyPress.Result {
        guard doc.hasForeground else { return .ignored }  // in case the preview kept focus when None was picked
        let step = arrowStep(press)
        doc.offset = IconDocument.clampedOffset(CGPoint(x: doc.offset.x + step.dx, y: doc.offset.y + step.dy))
        return .handled
    }
}

/// Faint centre lines across the artwork of a Mac preview `side` points wide, shown while a drag holds the
/// foreground on them.
struct CentreGuides: View {
    let side: CGFloat
    let vertical: Bool
    let horizontal: Bool

    var body: some View {
        let artwork = side * IconRenderer.macArtworkFraction
        ZStack {
            if vertical { Rectangle().fill(.white.opacity(0.7)).frame(width: 1, height: artwork) }
            if horizontal { Rectangle().fill(.white.opacity(0.7)).frame(width: artwork, height: 1) }
        }
        .allowsHitTesting(false)
    }
}
