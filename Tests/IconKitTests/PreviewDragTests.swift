import CoreGraphics
import Testing
@testable import IconKit

// A 512-point preview shows the 864/1024 artwork square at 432 points.
@Test(arguments: [(CGFloat(512), CGFloat(108)), (256, 54), (1024, 216)])
func dragMovesTheForegroundWithThePointer(previewSide: CGFloat, quarter: CGFloat) {
    // A quarter of the artwork square on screen moves the offset by 0.25, whatever the preview size.
    let r = PreviewDrag.offset(from: .zero, translation: CGSize(width: quarter, height: -quarter),
                               previewSide: previewSide, lockAxis: false)
    #expect(abs(r.offset.x - 0.25) < 1e-9 && abs(r.offset.y + 0.25) < 1e-9)
    #expect(!r.snappedX && !r.snappedY)
}

@Test func dragSnapsOntoTheCentreWithinThreePoints() {
    // At a 512-point preview, 2 points is inside the snap distance and 4 points is outside it.
    let inside = PreviewDrag.offset(from: .zero, translation: CGSize(width: 2, height: 4),
                                    previewSide: 512, lockAxis: false)
    #expect(inside.offset.x == 0 && inside.snappedX)
    #expect(abs(inside.offset.y - 4 / 432) < 1e-9 && !inside.snappedY)
    // Snapping is measured on screen, so the same 2 points snaps on a small preview too.
    let small = PreviewDrag.offset(from: CGPoint(x: 0.1, y: 0), translation: CGSize(width: -0.1 * 216 + 2, height: 0),
                                   previewSide: 256, lockAxis: false)
    #expect(small.offset.x == 0 && small.snappedX)
}

@Test func shiftLocksTheDragToItsLargerAxis() {
    let r = PreviewDrag.offset(from: CGPoint(x: 0.2, y: 0.2), translation: CGSize(width: 80, height: 30),
                               previewSide: 512, lockAxis: true)
    #expect(abs(r.offset.x - (0.2 + 80 / 432)) < 1e-9 && abs(r.offset.y - 0.2) < 1e-9)
}

@Test func dragStopsAtTheSidebarRange() {
    let r = PreviewDrag.offset(from: .zero, translation: CGSize(width: 5000, height: -5000),
                               previewSide: 512, lockAxis: false)
    #expect(r.offset == CGPoint(x: 0.5, y: -0.5))
}

@Test func aDragKeepsAFineOffsetOnTheAxisItDoesNotMove() {
    // A 0.5% offset (about 2 points here) sits inside the snap distance; a Shift-drag down must not reset it.
    let r = PreviewDrag.offset(from: CGPoint(x: 0.005, y: 0.2), translation: CGSize(width: 0, height: 50),
                               previewSide: 512, lockAxis: true)
    #expect(r.offset.x == 0.005 && !r.snappedX)
    #expect(abs(r.offset.y - (0.2 + 50 / 432)) < 1e-9)
}

@Test func aFreeDragStillSnapsAFineOffsetOnTheOtherAxis() {
    // Without Shift both axes follow the pointer, so a 0.5% offset inside the snap distance snaps to the centre.
    let r = PreviewDrag.offset(from: CGPoint(x: 0.005, y: 0.2), translation: CGSize(width: 0, height: 50),
                               previewSide: 512, lockAxis: false)
    #expect(r.offset.x == 0 && r.snappedX)
}

@Test func aShiftDragFromTheCentreShowsTheCentreGuide() {
    let r = PreviewDrag.offset(from: .zero, translation: CGSize(width: 2, height: 80),
                               previewSide: 512, lockAxis: true)
    #expect(r.offset.x == 0 && r.snappedX)
}

@Test func padSticksToEachCentreLineOnItsOwn() {
    let side: CGFloat = 60  // 3 points either side of the centre is a twentieth of the pad
    let near = PreviewDrag.padPoint(CGPoint(x: 0.5 + 0.04, y: 0.3), padSide: side)
    #expect(near == CGPoint(x: 0.5, y: 0.3))
    let both = PreviewDrag.padPoint(CGPoint(x: 0.47, y: 0.53), padSide: side)
    #expect(both == CGPoint(x: 0.5, y: 0.5))
    let away = PreviewDrag.padPoint(CGPoint(x: 0.5 + 0.06, y: 0.2), padSide: side)
    #expect(abs(away.x - 0.56) < 1e-9 && away.y == 0.2)
}

@Test func padStaysInsideTheSquare() {
    #expect(PreviewDrag.padPoint(CGPoint(x: -0.4, y: 1.7), padSide: 60) == CGPoint(x: 0, y: 1))
}
