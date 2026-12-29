import Foundation
import ImageIO
import Testing
@testable import IconKit

private func tempFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: "iconify-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func load(_ url: URL) throws -> CGImage {
    let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
    return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
}

private let opaque: [CGImageAlphaInfo] = [.none, .noneSkipLast, .noneSkipFirst]

private let expectedSizes = [
    "mac-1024.png": 1024, "appstore-1024.png": 1024, "iphone-180.png": 180, "ipad-152.png": 152,
    "ipad-pro-167.png": 167, "spotlight-120.png": 120, "settings-87.png": 87, "notification-60.png": 60,
]

@Test func exportWritesANamedFolderOfEightPNGs() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    var doc = named("Rocket")
    let folder = try IconExporter.destination(for: doc, in: parent)
    #expect(folder.lastPathComponent == "Rocket")
    try IconExporter.export(doc, to: folder)

    #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path) == ["Rocket"])
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    #expect(names == expectedSizes.keys.sorted())
    for (name, side) in expectedSizes {
        let image = try load(folder.appending(path: name))
        #expect(image.width == side && image.height == side, "\(name)")
        // Only the Mac icon keeps an alpha channel; the iOS icons are opaque.
        #expect(opaque.contains(image.alphaInfo) == (name != "mac-1024.png"), "\(name)")
    }
}

@Test func exportReplacesAnEarlierExport() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    let folder = try IconExporter.destination(for: named("My Icon"), in: parent)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    try Data("old".utf8).write(to: folder.appending(path: "mac-1024.png"))

    #expect(try IconExporter.needsReplacing(folder))
    try IconExporter.export(named("My Icon"), to: folder)
    #expect(try load(folder.appending(path: "mac-1024.png")).width == 1024)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 8)
}

@Test func exportRefusesAFolderWithOtherFiles() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    let folder = try IconExporter.destination(for: named("My Icon"), in: parent)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    try Data("keep me".utf8).write(to: folder.appending(path: "notes.txt"))

    #expect(throws: IconExportError.self) { try IconExporter.needsReplacing(folder) }
    #expect(throws: IconExportError.self) { try IconExporter.export(named("My Icon"), to: folder) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["notes.txt"])
}

@Test(arguments: ["", "   ", ".", "..", "a/b", "a:b"])
func invalidNamesAreRefused(name: String) throws {
    var doc = IconDocument()
    doc.name = name
    #expect(throws: IconExportError.self) { try IconExporter.destination(for: doc, in: URL(filePath: "/tmp")) }
    let error = #expect(throws: IconExportError.self) { try IconExporter.folderName(for: doc) }
    // The message stays generic: it neither quotes the name nor lists the rules.
    #expect(error?.localizedDescription == "Enter a valid name.")
}

@Test func renderErrorLeavesNoFolder() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    var doc = named("My Icon")
    doc.icon = "no-such-icon"
    let folder = try IconExporter.destination(for: doc, in: parent)
    #expect(throws: IconRenderError.unknownIcon("no-such-icon")) { try IconExporter.export(doc, to: folder) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path).isEmpty)
}

@Test func lockedParentMakesExportFailLoudly() throws {
    let parent = try tempFolder()
    try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: parent.path)
    defer {
        try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: parent.path)
        try? FileManager.default.removeItem(at: parent)
    }
    let folder = try IconExporter.destination(for: named("My Icon"), in: parent)
    #expect(throws: (any Error).self) { try IconExporter.export(named("My Icon"), to: folder) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: parent.path).isEmpty)
}

@Test func exportRefusesAFolderWhoseSubfolderHasAnIconName() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    let folder = try IconExporter.destination(for: named("My Icon"), in: parent)
    try FileManager.default.createDirectory(at: folder.appending(path: "mac-1024.png"), withIntermediateDirectories: true)
    #expect(throws: IconExportError.self) { try IconExporter.needsReplacing(folder) }
}

@Test func noneExportsTheBackgroundAlone() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    var doc = named("My Icon")
    doc.foregroundKind = .none
    doc.backgroundStyle = .solid
    let folder = try IconExporter.destination(for: doc, in: parent)
    try IconExporter.export(doc, to: folder)
    let iphone = PixelReader(try load(folder.appending(path: "iphone-180.png")))
    let corner = iphone.rgba(0, 0)
    #expect((0..<180).allSatisfy { x in (0..<180).allSatisfy { y in iphone.rgba(x, y) == corner } })
}

@Test func blankTextExportsTheBackgroundAlone() throws {
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    var doc = named("My Icon")
    doc.foregroundKind = .text
    doc.text = " "
    doc.backgroundStyle = .solid
    let folder = try IconExporter.destination(for: doc, in: parent)
    try IconExporter.export(doc, to: folder)
    let iphone = PixelReader(try load(folder.appending(path: "iphone-180.png")))
    let corner = iphone.rgba(0, 0)
    #expect((0..<180).allSatisfy { x in (0..<180).allSatisfy { y in iphone.rgba(x, y) == corner } })
}

@Test func aFolderFinderHasOpenedCanStillBeReplaced() throws {
    // Opening an export in Finder adds .DS_Store; saving over it again must still be allowed.
    let parent = try tempFolder()
    defer { try? FileManager.default.removeItem(at: parent) }
    let folder = try IconExporter.destination(for: named("My Icon"), in: parent)
    try IconExporter.export(named("My Icon"), to: folder)
    try Data().write(to: folder.appending(path: ".DS_Store"))
    #expect(try IconExporter.needsReplacing(folder))
    try IconExporter.export(named("My Icon"), to: folder)
    let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0 != ".DS_Store" }
    #expect(files.count == 8)
}

/// A new document with the given name; new documents start blank.
func named(_ name: String) -> IconDocument {
    var doc = IconDocument()
    doc.name = name
    return doc
}
