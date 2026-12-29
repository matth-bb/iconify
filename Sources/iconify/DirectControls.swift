import AppKit
import IconKit
import SwiftUI

extension View {
    /// Calls `onMove` with each click or drag location, and `onDoubleClick` on a double click in one spot.
    fileprivate func dragOrDoubleClick(onMove: @escaping (CGPoint) -> Void,
                                       onDoubleClick: @escaping () -> Void) -> some View {
        modifier(DragOrDoubleClick(onMove: onMove, onDoubleClick: onDoubleClick))
    }
}

/// A double click is two clicks that barely move, land in the same spot, and come within the system
/// double-click interval.
private struct DragOrDoubleClick: ViewModifier {
    let onMove: (CGPoint) -> Void
    let onDoubleClick: () -> Void
    @State private var lastClick: (time: Date, at: CGPoint)?

    func body(content: Content) -> some View {
        content.gesture(DragGesture(minimumDistance: 0)
            .onChanged { onMove($0.location) }
            .onEnded { drag in
                let now = Date(), point = drag.startLocation
                let isClick = hypot(drag.translation.width, drag.translation.height) < 3
                if isClick, let last = lastClick, now.timeIntervalSince(last.time) <= NSEvent.doubleClickInterval,
                   hypot(point.x - last.at.x, point.y - last.at.y) < 3 {
                    onDoubleClick()
                }
                lastClick = isClick ? (now, point) : nil
            })
    }
}

/// The draggable handle both direct controls share: a tinted dot with a white ring.
private struct Handle: View {
    /// Half the handle's width; each control insets its drawing by this much so the handle is never clipped.
    nonisolated static let radius: CGFloat = 6

    var body: some View {
        Circle().fill(.tint).overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .frame(width: Handle.radius * 2, height: Handle.radius * 2)
    }
}

/// A small dial for a linear gradient's angle: the dot on the rim points the way the gradient runs, from
/// Colour 1 towards Colour 2. Drag the dot or click the ring to aim it, sticking gently to the four
/// directions; arrow keys nudge it by 1°; a double click resets it to 90° (top to bottom).
struct AngleDial: View {
    @Binding var degrees: Double
    /// As large as a point pad, so it fills the same column.
    private let size = pointControlSide

    var body: some View {
        // One radius for the ring and the dot, so the dot's centre sits on the ring's stroke.
        let radius = size / 2 - Handle.radius
        let centre = CGPoint(x: size / 2, y: size / 2)
        let direction = IconDocument.linearDirection(degrees: degrees)
        let dot = CGPoint(x: centre.x + direction.dx * radius, y: centre.y + direction.dy * radius)
        ZStack {
            Circle().stroke(.secondary.opacity(0.5), lineWidth: 1.5).frame(width: radius * 2, height: radius * 2)
            Path { path in
                path.move(to: centre)
                path.addLine(to: dot)
            }
            .stroke(.tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            Circle().fill(.tint).frame(width: 4, height: 4).position(centre)
            Handle().position(dot)
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .dragOrDoubleClick(onMove: { aim(at: $0, centre: centre) }, onDoubleClick: { degrees = 90 })
        .focusable()
        .focusEffectDisabled()  // keeps keyboard focus and arrow keys, without the focus ring
        .onKeyPress(.rightArrow) { nudge(1) }
        .onKeyPress(.upArrow) { nudge(1) }
        .onKeyPress(.leftArrow) { nudge(-1) }
        .onKeyPress(.downArrow) { nudge(-1) }
        .help("Drag to aim the gradient; double-click to reset to 90°")
        .accessibilityRepresentation {
            Slider(value: $degrees, in: 0...359, step: 1) { Text("Gradient angle") }  // 0..<360, like the dial
                .accessibilityValue("\(Int(degrees.rounded())) degrees")
        }
    }

    private func aim(at point: CGPoint, centre: CGPoint) {
        let dx = point.x - centre.x, dy = point.y - centre.y
        guard hypot(dx, dy) > 2 else { return }  // too close to the centre to have a direction
        // Stick gently to the four directions; the snap also turns a rounded 360 into 0.
        degrees = IconDocument.snappedLinearAngle(IconDocument.linearAngle(dx: dx, dy: dy).rounded())
    }

    private func nudge(_ step: Double) -> KeyPress.Result {
        degrees = (degrees + step + 360).truncatingRemainder(dividingBy: 360)
        return .handled
    }
}

/// The side of a point pad's square; a pad's background can scale to it.
let pointPadSide: CGFloat = 64
/// A point pad's whole size, including the inset that keeps its handle unclipped; the angle dial matches it.
let pointControlSide = pointPadSide + Handle.radius * 2

/// The keys that nudge a point: the pad and the preview both use them.
let arrowKeys: Set<KeyEquivalent> = [.leftArrow, .rightArrow, .upArrow, .downArrow]

/// How far an arrow key nudges a point, as a fraction of its square: 1%, or 10% with Shift; y grows downward.
func arrowStep(_ press: KeyPress) -> CGVector {
    let step: CGFloat = press.modifiers.contains(.shift) ? 0.1 : 0.01
    return switch press.key {
    case .leftArrow: CGVector(dx: -step, dy: 0)
    case .rightArrow: CGVector(dx: step, dy: 0)
    case .upArrow: CGVector(dx: 0, dy: -step)
    default: CGVector(dx: 0, dy: step)
    }
}

/// A small square standing in for the icon, with a handle at a point inside it. Click or drag to move the
/// handle (it stays inside the square, and sticks gently to the centre lines); arrow keys nudge it by 1%, or
/// 10% with Shift; a double click, or the reset button at its corner (active once it has moved), puts it back in
/// the middle. The radial centre and the foreground position both use it.
struct PointPad<Background: View>: View {
    /// The point as a fraction of the square, y growing downward.
    @Binding var point: CGPoint
    /// Names the two axes for VoiceOver, e.g. "Gradient centre".
    let name: String
    /// Describes one axis's value for VoiceOver.
    let describe: (CGFloat) -> String
    @ViewBuilder let background: Background
    private let size = pointPadSide
    private static var centre: CGPoint { CGPoint(x: 0.5, y: 0.5) }

    var body: some View {
        // The reset button hangs off the pad's bottom-right corner without taking layout space, so the pad stays
        // centred in its slot; it is greyed out until the point moves.
        pad.overlay(alignment: .bottomTrailing) {
            Button("Reset", systemImage: "arrow.counterclockwise") { point = Self.centre }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Reset the \(name.lowercased()) to the middle")
                .disabled(point == Self.centre)
                .fixedSize()
                .alignmentGuide(.trailing) { $0[.leading] - 2 }
        }
    }

    @ViewBuilder private var pad: some View {
        // The square is inset by the handle's radius, so a handle at an edge or corner is drawn whole.
        let inset = Handle.radius
        let handle = CGPoint(x: inset + point.x * size, y: inset + point.y * size)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        ZStack {
            ZStack {
                background.clipShape(shape)
                shape.strokeBorder(.secondary.opacity(0.5), lineWidth: 1)
            }
            .frame(width: size, height: size)
            Handle().position(handle)
        }
        .frame(width: pointControlSide, height: pointControlSide)
        .contentShape(Rectangle())
        .dragOrDoubleClick(onMove: {
                               point = PreviewDrag.padPoint(CGPoint(x: ($0.x - inset) / size, y: ($0.y - inset) / size),
                                                            padSide: size)
                           },
                           onDoubleClick: { point = Self.centre })
        .focusable()
        .focusEffectDisabled()  // keeps keyboard focus and arrow keys, without the focus ring
        .onKeyPress(keys: arrowKeys) { press in
            let step = arrowStep(press)
            move(to: CGPoint(x: point.x + step.dx, y: point.y + step.dy))
            return .handled
        }
        .help("Drag to place the \(name.lowercased()); double-click to reset to the middle")
        .accessibilityRepresentation {
            VStack {
                Slider(value: $point.x, in: 0...1) { Text("\(name), horizontal") }
                    .accessibilityValue(describe(point.x))
                Slider(value: $point.y, in: 0...1) { Text("\(name), vertical") }
                    .accessibilityValue(describe(point.y))
            }
        }
    }

    private func move(to p: CGPoint) {
        point = CGPoint(x: min(max(p.x, 0), 1), y: min(max(p.y, 0), 1))
    }
}
