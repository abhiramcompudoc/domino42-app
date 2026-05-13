import XCTest

final class ApkGoldenTraceSuiteTests: XCTestCase {
    func testGoldenTraces_WhenPresent_ReplayAndMatchExpectations() throws {
        // Golden traces are optional initially; this harness should not fail the suite
        // just because no APK traces have been captured yet.
        let fm = FileManager.default
        let base = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ApkParity
            .appendingPathComponent("ApkParityTraces", isDirectory: true)

        guard fm.fileExists(atPath: base.path) else {
            throw XCTSkip("No APK traces folder yet: \(base.lastPathComponent)")
        }

        let files = try fm.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }

        guard !files.isEmpty else {
            throw XCTSkip("No APK traces found in \(base.lastPathComponent)")
        }

        for url in files {
            let data = try Data(contentsOf: url)
            try ApkParityRunner.run(logData: data, fileLabel: url.lastPathComponent)
        }
    }
}

