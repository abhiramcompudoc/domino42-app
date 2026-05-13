import XCTest
import SwiftUI
import GameUI
import GameCore

class SnapshotHarness: XCTestCase {
    /// iPhone 15 Pro Max logical size (points): 1290×2796 @3x => 430×932 points.
    static let canvasPoints = CGSize(width: 430, height: 932)
    static let canvasScale: CGFloat = 3

    static var isRecordMode: Bool {
        ProcessInfo.processInfo.environment["SNAPSHOT_RECORD"] == "1"
    }

    func assertSnapshot(
        name: String,
        view: some View,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        let rendered = try await Self.renderPNG(view: view)

        let goldenURL = Self.goldenURL(name: name)
        if Self.isRecordMode {
            try FileManager.default.createDirectory(at: goldenURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try rendered.write(to: goldenURL, options: .atomic)
            return
        }

        guard FileManager.default.fileExists(atPath: goldenURL.path) else {
            throw XCTSkip("Missing golden for \(name). Run with SNAPSHOT_RECORD=1 to record: \(goldenURL.path)")
        }

        let golden = try Data(contentsOf: goldenURL)
        if rendered == golden { return }

        let artifactsDir = Self.artifactsDirectory()
        try FileManager.default.createDirectory(at: artifactsDir, withIntermediateDirectories: true)

        let renderedURL = artifactsDir.appendingPathComponent("\(name).rendered.png")
        let goldenCopyURL = artifactsDir.appendingPathComponent("\(name).golden.png")
        let diffURL = artifactsDir.appendingPathComponent("\(name).diff.png")

        try rendered.write(to: renderedURL, options: .atomic)
        try golden.write(to: goldenCopyURL, options: .atomic)

        if let diff = Self.diffPNG(renderedPNG: rendered, goldenPNG: golden) {
            try diff.write(to: diffURL, options: .atomic)
        }

        XCTFail(
            "Snapshot mismatch for \(name). Artifacts written to: \(artifactsDir.path)",
            file: file,
            line: line
        )
    }
}

extension SnapshotHarness {
    static func projectRoot() -> URL {
        // In SwiftPM tests, cwd is typically the package root.
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    }

    static func goldenDirectory() -> URL {
        projectRoot()
            .appendingPathComponent("ui_refs")
            .appendingPathComponent("golden")
            .appendingPathComponent("iphone_15_pro_max")
    }

    static func goldenURL(name: String) -> URL {
        goldenDirectory().appendingPathComponent("\(name).png")
    }

    static func artifactsDirectory() -> URL {
        projectRoot()
            .appendingPathComponent("ui_refs")
            .appendingPathComponent("artifacts")
            .appendingPathComponent("iphone_15_pro_max")
    }

    @MainActor
    static func renderPNG(view: some View) throws -> Data {
        let v = view
            .frame(width: canvasPoints.width, height: canvasPoints.height)
            .background(Color.black)

        let renderer = ImageRenderer(content: v)
        renderer.proposedSize = ProposedViewSize(canvasPoints)
        renderer.scale = canvasScale

        #if canImport(UIKit)
        guard let uiImage = renderer.uiImage else { throw NSError(domain: "SnapshotHarness", code: 1) }
        guard let data = uiImage.pngData() else { throw NSError(domain: "SnapshotHarness", code: 2) }
        return data
        #elseif canImport(AppKit)
        guard let nsImage = renderer.nsImage else { throw NSError(domain: "SnapshotHarness", code: 1) }
        guard let tiff = nsImage.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: .png, properties: [:])
        else { throw NSError(domain: "SnapshotHarness", code: 2) }
        return data
        #else
        throw NSError(domain: "SnapshotHarness", code: 3)
        #endif
    }

    static func diffPNG(renderedPNG: Data, goldenPNG: Data) -> Data? {
        guard let a = PixelImage(pngData: renderedPNG),
              let b = PixelImage(pngData: goldenPNG),
              a.width == b.width,
              a.height == b.height
        else { return nil }
        return PixelImage.diff(a, b)?.pngData()
    }
}

