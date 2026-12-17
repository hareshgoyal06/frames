import CoreGraphics
import Testing
@testable import CaptureCore

struct CaptureGeometryTests {
    @Test func flipsOnlyTheVerticalOrigin() {
        let rect = CaptureGeometry.sourceRect(from: CGRect(x: 100, y: 50, width: 400, height: 300),
                                              in: CGSize(width: 1920, height: 1080))
        #expect(rect == CGRect(x: 100, y: 730, width: 400, height: 300))
    }

    @Test func keepsLogicalPointsOnRetinaDisplays() {
        let rect = CaptureGeometry.sourceRect(from: CGRect(x: 10, y: 20, width: 800, height: 600),
                                              in: CGSize(width: 1512, height: 982))
        #expect(rect == CGRect(x: 10, y: 362, width: 800, height: 600))
        let video = VideoSize(pointWidth: rect!.width, pointHeight: rect!.height, scale: 2)
        #expect(video.width == 1600)
        #expect(video.height == 1200)
    }

    @Test func clipsSelectionToOneDisplay() {
        let rect = CaptureGeometry.sourceRect(from: CGRect(x: -100, y: -50, width: 700, height: 800),
                                              in: CGSize(width: 500, height: 600))
        #expect(rect == CGRect(x: 0, y: 0, width: 500, height: 600))
    }

    @Test func reverseDragsAreStandardized() {
        let rect = CaptureGeometry.sourceRect(from: CGRect(x: 200, y: 300, width: -100, height: -200),
                                              in: CGSize(width: 500, height: 600))
        #expect(rect == CGRect(x: 100, y: 300, width: 100, height: 200))
    }

    @Test func invalidTinyAndOutsideSelectionsAreRejected() {
        let display = CGSize(width: 500, height: 600)
        for rect in [CGRect.zero, CGRect(x: 0, y: 0, width: 7, height: 100),
                     CGRect(x: 800, y: 0, width: 100, height: 100),
                     CGRect(x: Double.nan, y: 0, width: 100, height: 100),
                     CGRect(x: 0, y: 0, width: Double.infinity, height: 100)] {
            #expect(CaptureGeometry.sourceRect(from: rect, in: display) == nil)
        }
        #expect(CaptureGeometry.sourceRect(from: CGRect(x: 0, y: 0, width: 50, height: 50), in: .zero) == nil)
    }
}

struct RecordingCompletionTests {
    @Test func stoppingAloneNeverClaimsASavedVideo() {
        var progress = RecordingCompletion()
        #expect(progress.outcome == .waiting)
        progress.streamStopped = true
        #expect(progress.outcome == .waiting)
        progress.outputFinished = true
        #expect(progress.outcome == .saved)
    }

    @Test func outputFinalizesBeforeStreamStops() {
        var progress = RecordingCompletion()
        progress.outputFinished = true
        #expect(progress.outcome == .waiting)
        progress.streamStopped = true
        #expect(progress.outcome == .saved)
    }

    @Test func failureMustNotHideAnActiveStream() {
        var progress = RecordingCompletion()
        progress.failure = "Disk full"
        progress.outputFinished = true
        #expect(progress.outcome == .waiting)
        progress.streamStopped = true
        #expect(progress.outcome == .failed("Disk full"))
    }

    @Test func finalizationTimeoutIsNotASuccess() {
        var progress = RecordingCompletion()
        progress.streamStopped = true
        progress.failure = "Finalization timed out"
        #expect(progress.outcome == .failed("Finalization timed out"))
        progress.outputFinished = true
        #expect(progress.outcome == .failed("Finalization timed out"))
    }
}
