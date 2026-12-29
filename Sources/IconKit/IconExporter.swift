import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum IconExportError: LocalizedError {
    case encodingFailed(String)
    case invalidName
    case folderHasOtherFiles(URL)

    public var errorDescription: String? {
        switch self {
        case .encodingFailed(let name): "\(name) couldn't be encoded as a PNG."
        case .invalidName: "Enter a valid name."
        case .folderHasOtherFiles(let url):
            "\(url.path) already exists and holds files iconify didn't write, so it won't be replaced. Choose another name or location."
        }
    }
}

/// Writes a folder named after the icon, holding one PNG per icon type.
public enum IconExporter {
    private static func square(_ side: Int) -> @Sendable (IconDocument) throws -> CGImage {
        { try IconRenderer.squareImage($0, side: side) }
    }

    private static let outputs: [(name: String, render: @Sendable (IconDocument) throws -> CGImage)] = [
        ("mac-1024.png", IconRenderer.macImage),
        ("appstore-1024.png", square(1024)),
        ("iphone-180.png", square(180)),
        ("ipad-152.png", square(152)),
        ("ipad-pro-167.png", square(167)),
        ("spotlight-120.png", square(120)),
        ("settings-87.png", square(87)),
        ("notification-60.png", square(60)),
    ]
    static let fileNames = outputs.map(\.name)

    /// The icon's name as a folder name, or an error when it can't be one.
    public static func folderName(for doc: IconDocument) throws -> String {
        let name = doc.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.contains(":") else {
            throw IconExportError.invalidName
        }
        return name
    }

    /// The folder an export of `doc` into `parent` writes: `parent/<icon name>`.
    public static func destination(for doc: IconDocument, in parent: URL) throws -> URL {
        parent.appending(path: try folderName(for: doc), directoryHint: .isDirectory)
    }

    /// Whether saving to `folder` replaces an earlier export. Throws if the folder holds anything else,
    /// so a typed name can never replace an unrelated folder.
    public static func needsReplacing(_ folder: URL) throws -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory) else { return false }
        guard isDirectory.boolValue else { throw IconExportError.folderHasOtherFiles(folder) }
        let contents = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isRegularFileKey])
        guard try contents.allSatisfy({
            try $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
                && (fileNames.contains($0.lastPathComponent) || $0.lastPathComponent == ".DS_Store")
        }) else {
            throw IconExportError.folderHasOtherFiles(folder)
        }
        return true
    }

    /// Renders and encodes every icon before touching the disk, writes them into a temporary folder on the
    /// same volume, then moves that folder into place, replacing an earlier export in one step. A failure
    /// at any point leaves `folder` as it was.
    public static func export(_ doc: IconDocument, to folder: URL) throws {
        let replacing = try needsReplacing(folder)
        let files = try outputs.map { ($0.name, try pngData(try $0.render(doc), name: $0.name)) }

        let scratch = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                  appropriateFor: folder.deletingLastPathComponent(), create: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let staged = scratch.appending(path: folder.lastPathComponent, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staged, withIntermediateDirectories: false)
        for (name, data) in files {
            try data.write(to: staged.appending(path: name))
        }
        if replacing {
            _ = try FileManager.default.replaceItemAt(folder, withItemAt: staged)
        } else {
            try FileManager.default.moveItem(at: staged, to: folder)
        }
    }

    static func pngData(_ image: CGImage, name: String) throws -> Data {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw IconExportError.encodingFailed(name) }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw IconExportError.encodingFailed(name) }
        return data as Data
    }
}
