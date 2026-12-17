import Foundation
import Testing
@testable import CaptureCore

struct CaptureFilesTests {
    @Test func foldersAreSeparatedByCaptureType() {
        let files = CaptureFiles(home: URL(fileURLWithPath: "/tmp/example"))
        #expect(files.directory(for: .screenshot).path == "/tmp/example/Pictures/Frames")
        #expect(files.directory(for: .recording).path == "/tmp/example/Movies/Frames")
    }

    @Test func generatedNamesAreUniqueAndUseCorrectExtensions() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let files = CaptureFiles(home: home)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let first = try files.makeURL(for: .screenshot, date: date)
        let second = try files.makeURL(for: .screenshot, date: date)
        let video = try files.makeURL(for: .recording, date: date)
        #expect(first != second)
        #expect(first.lastPathComponent.hasPrefix("Screenshot-"))
        #expect(first.pathExtension == "png")
        #expect(video.lastPathComponent.hasPrefix("Recording-"))
        #expect(video.pathExtension == "mp4")
        #expect(FileManager.default.fileExists(atPath: first.deletingLastPathComponent().path))
        #expect(FileManager.default.fileExists(atPath: video.deletingLastPathComponent().path))
        // Generating a URL must not create or overwrite a capture.
        #expect(!FileManager.default.fileExists(atPath: first.path))
    }

    @Test func existingCaptureIsNotOverwritten() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let files = CaptureFiles(home: home)
        let first = try files.makeURL(for: .recording)
        let content = Data("existing recording".utf8)
        try content.write(to: first)
        let next = try files.makeURL(for: .recording)
        #expect(first != next)
        #expect(try Data(contentsOf: first) == content)
    }

    @Test func folderCreationErrorsArePropagated() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        try Data().write(to: home) // A file cannot be used as the home directory.
        #expect(throws: (any Error).self) {
            try CaptureFiles(home: home).makeURL(for: .screenshot)
        }
    }

    @Test func retinaRecordingIsCappedAt4K() {
        let size = VideoSize(pointWidth: 3024, pointHeight: 1964, scale: 2)
        #expect(size.width == 3324)
        #expect(size.height == 2160)
    }

    @Test func portraitAndUltrawideStayWithinEncoderLimits() {
        let portrait = VideoSize(pointWidth: 2160, pointHeight: 3840, scale: 2)
        #expect(portrait.width == 2160)
        #expect(portrait.height == 3840)
        let ultrawide = VideoSize(pointWidth: 5120, pointHeight: 1440, scale: 1)
        #expect(ultrawide.width == 3840)
        #expect(ultrawide.height == 1080)
    }

    @Test func smallWindowsAreNotUpscaledAndDimensionsAreEven() {
        let size = VideoSize(pointWidth: 801, pointHeight: 601, scale: 1)
        #expect(size.width == 800)
        #expect(size.height == 600)
    }

    @Test(arguments: [0.0, -1.0, Double.nan, Double.infinity, -Double.infinity])
    func invalidDimensionsAreSafe(value: Double) {
        let size = VideoSize(pointWidth: value, pointHeight: 100, scale: 2)
        #expect(size.width == 2)
        #expect(size.height == 2)
    }

    @Test func overflowAndInvalidScaleAreSafe() {
        for size in [
            VideoSize(pointWidth: .greatestFiniteMagnitude, pointHeight: 100, scale: 2),
            VideoSize(pointWidth: 100, pointHeight: 100, scale: 0),
            VideoSize(pointWidth: 100, pointHeight: .nan, scale: 1),
        ] {
            #expect(size.width == 2)
            #expect(size.height == 2)
        }
    }
}
