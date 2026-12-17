import Foundation

public enum CaptureKind: String, Codable, Sendable {
    case screenshot = "Screenshot"
    case recording = "Recording"

    public var fileExtension: String { self == .screenshot ? "png" : "mp4" }
}

public struct CaptureFiles: Sendable {
    public let home: URL

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    public func directory(for kind: CaptureKind) -> URL {
        home.appendingPathComponent(kind == .screenshot ? "Pictures" : "Movies")
            .appendingPathComponent("Frames", isDirectory: true)
    }

    public func makeURL(for kind: CaptureKind, date: Date = Date(), id: UUID = UUID()) throws -> URL {
        let directory = directory(for: kind)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let name = "\(kind.rawValue)-\(formatter.string(from: date))-\(id.uuidString)"
        return directory.appendingPathComponent(name).appendingPathExtension(kind.fileExtension)
    }
}

public struct VideoSize: Equatable, Sendable {
    public let width: Int
    public let height: Int

    /// Preserve aspect ratio, avoid upscaling, and stay within H.264's 4K dimensions.
    /// Even dimensions are required by the encoder. Both portrait and landscape are supported.
    public init(pointWidth: Double, pointHeight: Double, scale: Double) {
        guard pointWidth.isFinite, pointHeight.isFinite, scale.isFinite,
              pointWidth > 0, pointHeight > 0, scale > 0,
              (pointWidth * scale).isFinite, (pointHeight * scale).isFinite else {
            width = 2
            height = 2
            return
        }
        let pixelsWide = pointWidth * scale
        let pixelsHigh = pointHeight * scale
        let landscape = pixelsWide >= pixelsHigh
        let maxWidth = landscape ? 3840.0 : 2160.0
        let maxHeight = landscape ? 2160.0 : 3840.0
        let ratio = min(1, maxWidth / pixelsWide, maxHeight / pixelsHigh)
        width = max(2, Int(pixelsWide * ratio) / 2 * 2)
        height = max(2, Int(pixelsHigh * ratio) / 2 * 2)
    }
}
