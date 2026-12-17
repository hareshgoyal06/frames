import Foundation
import Testing
@testable import CaptureCore

struct CaptureHistoryTests {
    private func temporaryRoot() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    @Test func persistsCompletedCapturesAcrossLaunches() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("test.mp4")
        try Data("test fixture".utf8).write(to: url)
        let record = CaptureRecord(url: url, kind: .recording, duration: 62.5)
        let history = CaptureHistory(manifest: root.appendingPathComponent("state/captures.json"))
        #expect(try history.load().isEmpty)
        try history.save([record])
        #expect(try history.load() == [record])
        #expect(record.durationLabel == "1:02")
    }

    @Test func deduplicatesSortsAndBoundsHistory() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let records = try (0..<5).map { i in
            let url = root.appendingPathComponent("test-\(i).png")
            try Data().write(to: url)
            return CaptureRecord(url: url, kind: .screenshot, createdAt: Date(timeIntervalSince1970: Double(i)))
        }
        let history = CaptureHistory(manifest: root.appendingPathComponent("history.json"), limit: 3)
        let result = history.normalized(records + records)
        #expect(result == [records[4], records[3], records[2]])
    }

    @Test func ignoresMissingFilesDirectoriesAndInvalidExtensions() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let wrong = root.appendingPathComponent("not-a-video.txt")
        try Data().write(to: wrong)
        let directory = root.appendingPathComponent("folder.mp4")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let history = CaptureHistory(manifest: root.appendingPathComponent("history.json"))
        #expect(history.normalized([
            CaptureRecord(url: root.appendingPathComponent("missing.mp4"), kind: .recording),
            CaptureRecord(url: directory, kind: .recording),
            CaptureRecord(url: wrong, kind: .recording),
            CaptureRecord(url: URL(string: "https://example.com/video.mp4")!, kind: .recording),
        ]).isEmpty)
    }

    @Test func neverDiscoversPartialRecordingsByScanning() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let partial = root.appendingPathComponent("unfinished.mp4")
        try Data("unfinished".utf8).write(to: partial)
        let history = CaptureHistory(manifest: root.appendingPathComponent("history.json"))
        #expect(try history.load().isEmpty)
        try history.save([])
        #expect(try history.load().isEmpty)
        #expect(FileManager.default.fileExists(atPath: partial.path))
    }

    @Test func clearingHistoryNeverDeletesCaptures() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent("capture.png")
        let bytes = Data("test fixture".utf8)
        try bytes.write(to: url)
        let history = CaptureHistory(manifest: root.appendingPathComponent("history.json"))
        try history.save([CaptureRecord(url: url, kind: .screenshot)])
        try history.save([])
        #expect(try history.load().isEmpty)
        #expect(try Data(contentsOf: url) == bytes)
    }

    @Test func corruptedManifestReportsAnError() throws {
        let root = try temporaryRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let manifest = root.appendingPathComponent("history.json")
        try Data("not JSON".utf8).write(to: manifest)
        #expect(throws: (any Error).self) { try CaptureHistory(manifest: manifest).load() }
    }

    @Test func invalidDurationsCannotBreakEncodingOrLabels() throws {
        for duration in [Double.nan, .infinity, -1] {
            let record = CaptureRecord(url: URL(fileURLWithPath: "/tmp/test.mp4"), kind: .recording, duration: duration)
            #expect(record.duration == nil)
            #expect(record.durationLabel == nil)
            _ = try JSONEncoder().encode(record)
        }
    }
}
