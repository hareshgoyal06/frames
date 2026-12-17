import SwiftUI
import AppKit
import CaptureCore

struct CaptureMenu: View {
    @ObservedObject var capture: CaptureController
    @AppStorage("showRecentPreviews") private var showPreviews = true
    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                sectionTitle("CAPTURE", subtitle: "PNG · clipboard & file")
                LazyVGrid(columns: columns, spacing: 10) {
                    tile("Area", icon: "viewfinder", shortcut: "⌥⌘3", accent: true) { capture.takeScreenshot(.area) }
                    tile("Window", icon: "macwindow") { capture.takeScreenshot(.window) }
                }
                .disabled(capture.phase != .idle)
                tile("Screen", icon: "display", detail: "Choose a display") { capture.takeScreenshot(.screen) }
                    .disabled(capture.phase != .idle)

                sectionTitle("RECORD", subtitle: "MP4 · up to 4K / 30 fps")
                if capture.phase.isRecording {
                    recordingControls
                } else {
                    LazyVGrid(columns: columns, spacing: 10) {
                        tile("Area", icon: "viewfinder") { capture.chooseRecording(.area) }
                        tile("Window", icon: "macwindow") { capture.chooseRecording(.window) }
                    }
                    .disabled(capture.phase != .idle)
                    tile("Screen", icon: "display", detail: "Choose a display") { capture.chooseRecording(.screen) }
                        .disabled(capture.phase != .idle)
                }
                HStack(spacing: 20) {
                    Toggle(isOn: $capture.systemAudio) { Label("System audio", systemImage: "speaker.wave.2") }
                    Toggle(isOn: $capture.microphone) { Label("Microphone", systemImage: "mic") }
                }
                .toggleStyle(.checkbox).font(.caption)
                .disabled(capture.phase != .idle)

                if capture.phase != .idle && !capture.phase.isRecording {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(capture.phase == .selecting ? capture.selectionHint : capture.phase.label)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let message = capture.message {
                    Text(message).font(.caption)
                        .foregroundStyle(capture.isError ? Color.red : Color.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                RecentCaptures(library: capture.library)
                Divider()
                footer
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .frame(width: 416, height: 700)
        .background(.regularMaterial)
        .tint(.teal)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "viewfinder")
                .font(.system(size: 23, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(.teal.gradient, in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 2) {
                Text("Frames").font(.title3.bold())
                Text("Your screen, kept local.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Dev")
                .font(.caption.monospaced()).foregroundStyle(.tertiary)
        }
    }

    private func sectionTitle(_ title: String, subtitle: String) -> some View {
        HStack {
            Text(title).font(.caption.weight(.semibold)).tracking(1)
            Spacer()
            Text(subtitle).font(.caption2)
        }
        .foregroundStyle(.secondary)
    }

    private var recordingControls: some View {
        VStack(spacing: 12) {
            HStack {
                Circle().fill(.red).frame(width: 8, height: 8)
                Text(capture.phase == .stopping ? "Finalizing video…" : "Recording")
                    .font(.callout.weight(.semibold))
                Spacer()
                if let start = capture.recordingStartedAt {
                    Text(start, style: .timer).monospacedDigit()
                }
            }
            Button {
                Task { await capture.stopRecording() }
            } label: {
                HStack {
                    Label("Stop & save", systemImage: "stop.fill")
                    Spacer()
                    Text("⌥⌘5").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 7)
            }
            .buttonStyle(.borderedProminent).tint(.red)
            .disabled(capture.phase != .recording)
        }
        .padding(14)
        .background(.red.opacity(0.07), in: RoundedRectangle(cornerRadius: 14))
    }

    private var footer: some View {
        HStack(spacing: 20) {
            Menu {
                Button("Screenshots") { capture.openFolder(.screenshot) }
                Button("Recordings") { capture.openFolder(.recording) }
            } label: { Image(systemName: "folder") }
            .help("Open capture folders")
            Button { capture.library.showAll() } label: { Image(systemName: "clock") }
                .help("Recent captures")
            Menu {
                Toggle("Copy screenshots to clipboard", isOn: $capture.copyScreenshots)
                    .disabled(capture.phase != .idle)
                Toggle("Show capture previews", isOn: $showPreviews)
                Divider()
                Button("Screen recording permissions…") { capture.openPermissions() }
                Button("Clear recent list (keep files)", role: .destructive) { capture.library.clear() }
            } label: { Image(systemName: "gearshape") }
            .help("Settings")
            Spacer()
            Button { NSApplication.shared.terminate(nil) } label: { Label("Quit", systemImage: "power") }
                .disabled(capture.phase != .idle)
        }
        .buttonStyle(.plain)
        .menuStyle(.borderlessButton)
        .fixedSize(horizontal: false, vertical: true)
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private func tile(_ title: String, icon: String, shortcut: String? = nil,
                      detail: String? = nil, accent: Bool = false, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                    .frame(width: 30, height: 30)
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                Text(title).font(.callout.weight(.semibold))
                Spacer(minLength: 2)
                if let shortcut { Text(shortcut).font(.caption).foregroundStyle(.secondary) }
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(accent ? Color.teal.opacity(0.18) : Color.primary.opacity(0.055),
                        in: RoundedRectangle(cornerRadius: 13))
            .contentShape(RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(detail ?? "")")
    }
}
