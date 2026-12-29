import CoreGraphics

/// Reads 8-bit RGBA pixels from any CGImage, with (0, 0) at the top-left.
struct PixelReader {
    let width: Int, height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) {
        let width = image.width, height = image.height
        self.width = width
        self.height = height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        buffer.withUnsafeMutableBytes { raw in
            let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        bytes = buffer
    }

    /// (r, g, b, a) at column x, row y counted from the top.
    func rgba(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int, a: Int) {
        let i = (y * width + x) * 4
        return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]), Int(bytes[i + 3]))
    }

    /// Bounding box (minX, minY, maxX, maxY), from the top-left, of every pixel that differs from `background`
    /// by more than a small tolerance.
    func inkBounds(differingFrom background: (r: Int, g: Int, b: Int, a: Int)) -> (minX: Int, minY: Int, maxX: Int, maxY: Int)? {
        var box: (minX: Int, minY: Int, maxX: Int, maxY: Int)?
        for y in 0..<height {
            for x in 0..<width {
                let p = rgba(x, y)
                guard abs(p.r - background.r) + abs(p.g - background.g) + abs(p.b - background.b) > 60 else { continue }
                box = (min(box?.minX ?? x, x), min(box?.minY ?? y, y), max(box?.maxX ?? x, x), max(box?.maxY ?? y, y))
            }
        }
        return box
    }

    /// Centre, measured from the top-left, of the pixels that differ from `background` by more than a small tolerance.
    func inkCentre(differingFrom background: (r: Int, g: Int, b: Int, a: Int)) -> (x: Double, y: Double)? {
        var sumX = 0.0, sumY = 0.0, count = 0.0
        for y in stride(from: 0, to: height, by: 4) {
            for x in stride(from: 0, to: width, by: 4) {
                let p = rgba(x, y)
                if abs(p.r - background.r) + abs(p.g - background.g) + abs(p.b - background.b) > 60 {
                    sumX += Double(x); sumY += Double(y); count += 1
                }
            }
        }
        return count > 0 ? (sumX / count, sumY / count) : nil
    }
}
