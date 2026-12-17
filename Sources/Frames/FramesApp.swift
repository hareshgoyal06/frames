import SwiftUI
import AppKit

@main
struct FramesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            CaptureMenu(capture: delegate.capture)
        } label: {
            StatusIcon(capture: delegate.capture)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct StatusIcon: View {
    @ObservedObject var capture: CaptureController

    var body: some View {
        Image(systemName: capture.phase.isRecording ? "record.circle.fill" : "viewfinder")
            .accessibilityLabel(capture.phase.isRecording ? "Frames is recording" : "Frames")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // Own the controller from launch, including captures started by a global shortcut
    // before the user has ever opened the menu.
    let capture = CaptureController()

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard capture.phase != .idle else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = "Finish capturing before quitting"
        alert.informativeText = "Stop your recording and wait for it to save, or cancel the current selection."
        alert.addButton(withTitle: "OK")
        alert.runModal()
        return .terminateCancel
    }
}
