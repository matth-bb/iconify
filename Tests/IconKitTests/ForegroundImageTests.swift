import Foundation
import ImageIO
import Testing
@testable import IconKit

private func writeJPEG(width: Int, height: Int, orientation: Int) throws -> URL {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let url = FileManager.default.temporaryDirectory.appending(path: "iconify-\(UUID().uuidString).jpg")
    let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil))
    CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyOrientation: orientation] as CFDictionary)
    #expect(CGImageDestinationFinalize(dest))
    return url
}

@Test func loadAppliesOrientation() throws {
    let url = try writeJPEG(width: 40, height: 20, orientation: 6)  // 6: rotate 90° to display
    defer { try? FileManager.default.removeItem(at: url) }
    let image = try ForegroundImage.load(from: url)
    #expect(image.cgImage.width == 20 && image.cgImage.height == 40)
    #expect(image.name == url.lastPathComponent)
}

@Test func loadCapsLargeImages() throws {
    let url = try writeJPEG(width: 4000, height: 1000, orientation: 1)
    defer { try? FileManager.default.removeItem(at: url) }
    let image = try ForegroundImage.load(from: url)
    #expect(image.cgImage.width == ForegroundImage.maxPixelSize && image.cgImage.height == 512)
}

@Test func loadFailsLoudlyOnANonImage() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "iconify-\(UUID().uuidString).png")
    try Data("not an image".utf8).write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(throws: CocoaError.self) { try ForegroundImage.load(from: url) }
}
