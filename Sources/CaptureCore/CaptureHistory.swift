import Foundation

public struct CaptureRecord: Identifiable, Codable, Equatable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let kind: CaptureKind
    public let createdAt: Date
    public let duration: Double?

    public init(url: URL, kind: CaptureKind, createdAt: Date = Date(), duration: Double? = nil) {
        self.url = url
        self.kind = kind
        self.createdAt = createdAt
        self.duration = duration.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
    }

    public var durationLabel: String? {
        guard let duration, duration.isFinite, duration >= 0 else { return nil }
        let seconds = Int(min(duration, 359_999))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

/// Only explicitly completed captures enter this manifest. Never infer that an
/// MP4 is complete by scanning the output folder: it might be a partial recording.
public struct CaptureHistory: Sendable {
    public let manifest: URL
    public let limit: Int

    public init(manifest: URL, limit: Int = 60) {
        self.manifest = manifest
        self.limit = max(0, limit)
    }

    public func load() throws -> [CaptureRecord] {
        guard FileManager.default.fileExists(atPath: manifest.path) else { return [] }
        return normalized(try JSONDecoder().decode([CaptureRecord].self, from: Data(contentsOf: manifest)))
    }

    public func save(_ records: [CaptureRecord]) throws {
        try FileManager.default.createDirectory(at: manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(normalized(records)).write(to: manifest, options: .atomic)
    }

    public func normalized(_ records: [CaptureRecord]) -> [CaptureRecord] {
        var seen = Set<URL>()
        return Array(records.sorted { $0.createdAt > $1.createdAt }.filter {
            $0.url.isFileURL && $0.url.pathExtension.lowercased() == $0.kind.fileExtension &&
            (try? $0.url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true &&
            seen.insert($0.url.standardizedFileURL).inserted
        }.prefix(limit))
    }
}
