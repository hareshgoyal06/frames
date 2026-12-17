import SwiftUI
import AppKit
import CaptureCore

struct CaptureMenu: View {
    @ObservedObject var capture: CaptureController

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "viewfinder")
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Frames").font(.headline)
                    Text("Capture a moment. Keep it local.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }

            if capture.phase.isRecording {
                HStack {
                    Circle().fill(.red).frame(width: 8, height: 8)
                    Text(capture.phase == .stopping ? "Saving recording…" : "Recording")
                    Spacer()
                    if let start = capture.recordingStartedAt {
                        Text(start, style: .timer).monospacedDigit()
                    }
                }
                Button {
                    Task { await capture.stopRecording() }
                } label: {
                    Label("Stop & save recording", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(capture.phase != .recording)
            } else {
                VStack(spacing: 8) {
                    action("Capture region", icon: "selection.pin.in.out", shortcut: "⌥⌘3") {
                        capture.takeScreenshot(window: false)
                    }
                    action("Capture window", icon: "macwindow") {
                        capture.takeScreenshot(window: true)
                    }
                    action("Record screen or window", icon: "record.circle", shortcut: "⌥⌘5") {
                        capture.chooseRecording()
                    }
                }
                .disabled(capture.phase != .idle)

                if capture.phase != .idle {
                    HStack {
                        ProgressView().controlSize(.small)
                        Text(capture.phase.label).font(.caption)
                    }
                }
            }

            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Copy screenshots to clipboard", isOn: $capture.copyScreenshots)
                Toggle("Record system audio", isOn: $capture.systemAudio)
                Toggle("Record microphone", isOn: $capture.microphone)
            }
            .toggleStyle(.checkbox)
            .disabled(capture.phase != .idle)
            .font(.callout)

            if let message = capture.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(capture.isError ? Color.red : Color.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let last = capture.lastCapture {
                HStack {
                    Button("Open last capture") { NSWorkspace.shared.open(last) }
                    Spacer()
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([last])
                    }
                }
                .font(.caption)
            }
            Divider()
            HStack {
                Menu("Capture folders") {
                    Button("Screenshots") { capture.openFolder(.screenshot) }
                    Button("Recordings") { capture.openFolder(.recording) }
                }
                .menuStyle(.borderlessButton)
                Button("Permissions") { capture.openPermissions() }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .disabled(capture.phase != .idle)
            }
            .font(.caption)
            Text("PNG → Pictures/Frames · MP4 → Movies/Frames")
                .font(.system(size: 10)).foregroundStyle(.tertiary)
        }
        .padding(18)
        .frame(width: 360)
    }

    private func action(_ title: String, icon: String, shortcut: String? = nil,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
        }
        .buttonStyle(.bordered)
    }
}
