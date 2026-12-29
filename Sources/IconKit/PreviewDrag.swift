import CoreGraphics

/// Centre-line snapping for the preview drag and the sidebar's point pads. A drag on the Mac preview becomes a
/// foreground offset in the document's units (a fraction of the artwork square, y growing downward), so it moves
/// the foreground with the pointer at any preview size.
public enum PreviewDrag {
    /// How close to the centre, in on-screen points, the foreground snaps onto a centre line. Measured on screen so
    /// it feels the same at any size; 3 points makes the centre easy to find without blocking small offsets nearby.
    public static let snapPoints: CGFloat = 3

    public struct Result: Equatable {
        public var offset: CGPoint
        /// Whether each axis snapped onto the centre line, so the preview can show its guide.
        public var snappedX: Bool
        public var snappedY: Bool
    }

    /// The offset after dragging by `translation` points from `start`, on a Mac preview `previewSide` points
    /// wide. `lockAxis` (Shift) keeps only the drag's larger axis.
    public static func offset(from start: CGPoint, translation: CGSize, previewSide: CGFloat,
                              lockAxis: Bool) -> Result {
        let artworkSide = previewSide * IconRenderer.macArtworkFraction
        let dx = translation.width / artworkSide, dy = translation.height / artworkSide
        // Shift keeps the drag's larger axis; the other axis keeps its start value, so a fine offset there survives.
        let lockedX = lockAxis && abs(translation.width) < abs(translation.height)
        let lockedY = lockAxis && !lockedX
        let moved = IconDocument.clampedOffset(CGPoint(x: lockedX ? start.x : start.x + dx,
                                                       y: lockedY ? start.y : start.y + dy))
        func settle(_ value: CGFloat, locked: Bool) -> (CGFloat, Bool) {
            if locked { return (value, value == 0) }  // on the centre line only if it already is
            return snappedToCentre(value, side: artworkSide)
        }
        let (x, snappedX) = settle(moved.x, locked: lockedX)
        let (y, snappedY) = settle(moved.y, locked: lockedY)
        return Result(offset: CGPoint(x: x, y: y), snappedX: snappedX, snappedY: snappedY)
    }

    /// A value measured from a centre line, snapped onto it when within `snapPoints` on screen, where one
    /// unit of the value spans `side` points. The preview and the sidebar's point pads share it.
    public static func snappedToCentre(_ value: CGFloat, side: CGFloat) -> (value: CGFloat, snapped: Bool) {
        abs(value) < snapPoints / side ? (0, true) : (value, false)
    }

    /// A dragged point pad position (each axis 0...1, centre 0.5), kept inside the pad and snapped to its
    /// centre lines one axis at a time, on a pad `padSide` points wide.
    public static func padPoint(_ p: CGPoint, padSide: CGFloat) -> CGPoint {
        func settle(_ v: CGFloat) -> CGFloat { snappedToCentre(min(max(v, 0), 1) - 0.5, side: padSide).value + 0.5 }
        return CGPoint(x: settle(p.x), y: settle(p.y))
    }
}
