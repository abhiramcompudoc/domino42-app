import XCTest

final class NoApkVisualsGuardTests: XCTestCase {
    func testProductionSourcesDoNotReferenceApkThemeOrAssets() throws {
        // Guardrail against accidentally reintroducing APK-derived visuals.
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let sources = root.appendingPathComponent("Sources", isDirectory: true)
        let fm = FileManager.default

        func walk(_ dir: URL) throws -> [URL] {
            let items = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
            var out: [URL] = []
            for u in items {
                let isDir = (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    out.append(contentsOf: try walk(u))
                } else {
                    out.append(u)
                }
            }
            return out
        }

        let files = try walk(sources).filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)

        // Explicit allow-list: these implementation files may remain for reference/compat,
        // but they must not be used by production UI once migration is complete.
        let allowedBasenames: Set<String> = [
            "ApkTheme.swift",
            "ApkAssets.swift",
        ]

        for f in files {
            if allowedBasenames.contains(f.lastPathComponent) { continue }
            let text = try String(contentsOf: f)
            if text.contains("ApkTheme") || text.contains("ApkAssets") {
                XCTFail("Found APK visual reference in \(f.path)")
            }
        }
    }
}

