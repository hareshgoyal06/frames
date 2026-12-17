import Foundation
import CoreGraphics

public enum CaptureGeometry {
    /// AppKit view-local coordinates have a bottom-left origin. ScreenCaptureKit's
    /// sourceRect uses display-local logical points with a top-left origin.
    /// Never add the display's global origin or multiply this rectangle by Retina scale.
    public static func sourceRect(from selection: CGRect, in displaySize: CGSize) -> CGRect? {
        let values = [selection.origin.x, selection.origin.y, selection.width, selection.height,
                      displaySize.width, displaySize.height]
        guard values.allSatisfy({ $0.isFinite }), displaySize.width > 0, displaySize.height > 0 else { return nil }
        let rect = selection.standardized.intersection(CGRect(origin: .zero, size: displaySize))
        guard !rect.isNull, rect.width >= 8, rect.height >= 8 else { return nil }
        return CGRect(x: rect.minX, y: displaySize.height - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// A stream stopping and an MP4 finishing are separate events, in either order.
public struct RecordingCompletion: Sendable {
    public enum Outcome: Equatable, Sendable {
        case waiting, saved, failed(String)
    }
    public var streamStopped = false
    public var outputFinished = false
    public var failure: String?

    public init() {}

    public var outcome: Outcome {
        guard streamStopped else { return .waiting }
        if let failure { return .failed(failure) }
        return outputFinished ? .saved : .waiting
    }
}
