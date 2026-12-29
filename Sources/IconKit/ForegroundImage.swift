import Foundation
import ImageIO

/// An imported foreground picture and the file name it came from.
public struct ForegroundImage {
    public var cgImage: CGImage
    public var name: String

    public init(cgImage: CGImage, name: String) {
        self.cgImage = cgImage
        self.name = name
    }

    /// Largest side kept after import: twice the 1024 px canvas, so big photos don't slow every render.
    static let maxPixelSize = 2048

    /// Loads an image file the right way up (applying its EXIF orientation) and no larger than `maxPixelSize`.
    public static func load(from url: URL) throws -> ForegroundImage {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: url.path]) }
        return ForegroundImage(cgImage: image, name: url.lastPathComponent)
    }
}
