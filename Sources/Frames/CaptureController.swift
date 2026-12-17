import AppKit
import AVFoundation
import CaptureCore
import Combine
import CoreGraphics
@preconcurrency import ScreenCaptureKit

enum CaptureMode { case area, window, screen }

@MainActor
final class CaptureController: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle, screenshot, selecting, starting, recording, stopping

        var isRecording: Bool { self == .recording || self == .stopping }
        var label: String {
            switch self {
            case .idle: "Ready"
            case .screenshot: "Select a region or window. Esc cancels."
            case .selecting: "Choose what to record in the macOS picker."
            case .starting: "Starting recording…"
            case .recording: "Recording"
            case .stopping: "Saving recording…"
            }
        }
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var message: String?
    @Published private(set) var isError = false
    @Published private(set) var lastCapture: URL?
    @Published private(set) var recordingStartedAt: Date?
    @Published private(set) var selectionHint = "Choose what to record in the macOS picker."
    let library = CaptureLibrary()
    private let selector = ScreenSelector()
    private var usesSystemPicker = false
    @Published var copyScreenshots = true {
        didSet { UserDefaults.standard.set(copyScreenshots, forKey: "copyScreenshots") }
    }
    @Published var systemAudio = false {
        didSet { UserDefaults.standard.set(systemAudio, forKey: "systemAudio") }
    }
    @Published var microphone = false {
        didSet { UserDefaults.standard.set(microphone, forKey: "microphone") }
    }

    private let files = CaptureFiles()
    private let hotKeys = HotKeys()
    private var screenshotProcess: Process?
    private var stream: SCStream?
    private var recordingOutput: SCRecordingOutput?
    private var recordingURL: URL?
    private var sessionID: UUID?
    private var completion = RecordingCompletion()
    private var stopInProgress = false
    private var finalizationWatchdog: Task<Void, Never>?
    private var interruption: String?

    override init() {
        super.init()
        let defaults = UserDefaults.standard
        defaults.register(defaults: ["copyScreenshots": true, "systemAudio": false, "microphone": false])
        copyScreenshots = defaults.bool(forKey: "copyScreenshots")
        systemAudio = defaults.bool(forKey: "systemAudio")
        microphone = defaults.bool(forKey: "microphone")
        SCContentSharingPicker.shared.add(self)
        if !hotKeys.register(action: { [weak self] id in
            guard let self else { return }
            if id == 1 { self.takeScreenshot(.area) }
            if id == 2 {
                if self.phase == .recording {
                    Task { await self.stopRecording() }
                } else {
                    self.chooseRecording()
                }
            }
        }) {
            notify("A shortcut is already in use. Use the menu buttons instead.", error: true)
        }
    }

    func takeScreenshot(_ mode: CaptureMode) {
        guard phase == .idle, requireScreenPermission() else { return }
        phase = .screenshot
        message = nil
        hidePanel()
        Task {
            defer { phase = .idle; screenshotProcess = nil }
            do {
                try await Task.sleep(for: .milliseconds(250))
                let url = try files.makeURL(for: .screenshot)
                if mode == .screen {
                    guard let selection = await selector.select(.display) else {
                        notify("Screenshot cancelled.")
                        return
                    }
                    let filter = try await displayFilter(for: selection)
                    try await Task.sleep(for: .milliseconds(150))
                    let configuration = SCStreamConfiguration()
                    configuration.width = Int(filter.contentRect.width * Double(filter.pointPixelScale))
                    configuration.height = Int(filter.contentRect.height * Double(filter.pointPixelScale))
                    configuration.showsCursor = false
                    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                    guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                        throw NSError(domain: "Frames", code: 2, userInfo: [NSLocalizedDescriptionKey: "Couldn't encode the screenshot."])
                    }
                    try png.write(to: url, options: .atomic)
                } else {
                    let status = try await runScreenshot(url: url, window: mode == .window)
                    guard FileManager.default.fileExists(atPath: url.path) else {
                        notify("No screenshot saved. Selection was cancelled, or screen access is unavailable. Use Permissions if this was unexpected.")
                        return
                    }
                    guard status == 0 else {
                        notify("Screenshot capture failed. Check permissions and available disk space.", error: true)
                        return
                    }
                }
                guard let image = NSImage(contentsOf: url), image.isValid else {
                    notify("The screenshot could not be read.", error: true)
                    return
                }
                var copied = false
                if copyScreenshots {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.writeObjects([image])
                }
                lastCapture = url
                library.add(url: url, kind: .screenshot)
                notify(copied ? "Screenshot saved and copied to clipboard." : "Screenshot saved to Pictures/Frames.")
            } catch {
                notify("Screenshot failed: \(error.localizedDescription)", error: true)
            }
        }
    }

    private func requireScreenPermission() -> Bool {
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            notify("Allow Frames in System Settings → Privacy & Security → Screen & System Audio Recording, then quit and reopen the app if macOS requests it.", error: true)
            return false
        }
        return true
    }

    private func displayFilter(for selection: ScreenSelection) async throws -> SCContentFilter {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == selection.displayID }) else {
            throw NSError(domain: "Frames", code: 1, userInfo: [NSLocalizedDescriptionKey: "The selected display is no longer connected."])
        }
        let ownApps = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        return SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])
    }

    private func runScreenshot(url: URL, window: Bool) async throws -> Int32 {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-i", window ? "-w" : "-s", "-o", "-x", "-t", "png", url.path]
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { process in
                continuation.resume(returning: process.terminationStatus)
            }
            screenshotProcess = process
            do { try process.run() }
            catch { continuation.resume(throwing: error) }
        }
    }

    func chooseRecording(_ mode: CaptureMode? = nil) {
        guard phase == .idle else { return }
        if mode == .area, !requireScreenPermission() { return }
        usesSystemPicker = mode != .area
        selectionHint = mode == .area ? "Drag an area to record. Release to start; Esc cancels." : "Choose what to record in the macOS picker."
        phase = .selecting
        message = nil
        hidePanel()
        Task {
            if microphone {
                let allowed = await AVCaptureDevice.requestAccess(for: .audio)
                guard allowed else {
                    resetRecording()
                    notify("Microphone access was denied. Disable Record microphone, or allow it in System Settings → Privacy & Security → Microphone.", error: true)
                    return
                }
            }
            if mode == .area {
                guard let selection = await selector.select(.area) else {
                    resetRecording()
                    notify("Recording cancelled.")
                    return
                }
                do {
                    let filter = try await displayFilter(for: selection)
                    try await Task.sleep(for: .milliseconds(150))
                    await startRecording(filter: filter, sourceRect: selection.sourceRect)
                } catch {
                    resetRecording()
                    notify("Couldn't prepare area recording: \(error.localizedDescription)", error: true)
                }
                return
            }
            let picker = SCContentSharingPicker.shared
            var configuration = SCContentSharingPickerConfiguration()
            configuration.allowedPickerModes = mode == .window ? [.singleWindow] : mode == .screen ? [.singleDisplay] : [.singleDisplay, .singleWindow]
            configuration.allowsChangingSelectedContent = false
            configuration.excludedBundleIDs = [Bundle.main.bundleIdentifier ?? "local.frames.app"]
            picker.defaultConfiguration = configuration
            picker.maximumStreamCount = 1
            picker.isActive = true
            picker.present()
        }
    }

    private func startRecording(filter: SCContentFilter, sourceRect: CGRect? = nil) async {
        guard phase == .selecting else { return }
        phase = .starting
        let id = UUID()
        sessionID = id
        do {
            let url = try files.makeURL(for: .recording)
            let rect = sourceRect ?? filter.contentRect
            let size = VideoSize(pointWidth: rect.width, pointHeight: rect.height,
                                 scale: Double(filter.pointPixelScale))
            let configuration = SCStreamConfiguration()
            if let sourceRect { configuration.sourceRect = sourceRect }
            configuration.width = size.width
            configuration.height = size.height
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
            configuration.showsCursor = true
            configuration.scalesToFit = true
            configuration.ignoreShadowsSingleWindow = true
            configuration.capturesAudio = systemAudio
            configuration.excludesCurrentProcessAudio = true
            configuration.captureMicrophone = microphone
            configuration.sampleRate = 48_000
            configuration.channelCount = 2

            let outputConfiguration = SCRecordingOutputConfiguration()
            outputConfiguration.outputURL = url
            outputConfiguration.outputFileType = .mp4
            outputConfiguration.videoCodecType = .h264
            let output = SCRecordingOutput(configuration: outputConfiguration, delegate: self)
            let newStream = SCStream(filter: filter, configuration: configuration, delegate: self)
            stream = newStream
            recordingOutput = output
            recordingURL = url
            try newStream.addRecordingOutput(output)
            try await newStream.startCapture()
            // The recording-output delegate, not startCapture, confirms the file is recording.
        } catch {
            guard sessionID == id else { return }
            await failRecording("Couldn't start recording: \(error.localizedDescription)")
        }
    }

    func stopRecording() async {
        guard phase == .recording else { return }
        await stopStreamAndFinalize()
    }

    private func finishRecording(_ output: SCRecordingOutput) async {
        guard output === recordingOutput else { return }
        completion.outputFinished = true
        // An output can finish before its stream (for example after a system change).
        await stopStreamAndFinalize()
    }

    private func failRecording(_ detail: String) async {
        completion.failure = detail
        await stopStreamAndFinalize()
    }

    private func stopStreamAndFinalize() async {
        guard let id = sessionID else { return }
        phase = .stopping
        if completion.streamStopped {
            completeRecordingIfReady()
            return
        }
        // Delegate callbacks can arrive while stopCapture is suspended. Only one task
        // owns stopping, and every suspended task must still belong to this session.
        guard !stopInProgress else { return }
        stopInProgress = true
        do {
            if let stream { try await stream.stopCapture() }
        } catch {
            guard sessionID == id else { return }
            let nsError = error as NSError
            let alreadyStopped = nsError.domain == SCStreamErrorDomain &&
                [SCStreamError.attemptToStopStreamState.rawValue,
                 SCStreamError.userStopped.rawValue].contains(nsError.code)
            if !completion.streamStopped && !alreadyStopped {
                stopInProgress = false
                phase = .recording
                notify("Capture could not be stopped: \(error.localizedDescription). Retry Stop, or stop sharing from the macOS recording indicator. The capture may still be active.", error: true)
                return
            }
        }
        guard sessionID == id else { return }
        stopInProgress = false
        completion.streamStopped = true
        completeRecordingIfReady()
    }

    private func completeRecordingIfReady() {
        switch completion.outcome {
        case .waiting:
            // Never promote a file to success merely because it exists. If the system
            // never delivers finalization, recover the UI and leave the partial file.
            if completion.streamStopped, finalizationWatchdog == nil, let id = sessionID {
                finalizationWatchdog = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(30)) } catch { return }
                    guard let self, self.sessionID == id else { return }
                    self.completion.failure = "Timed out waiting for the video file to finalize."
                    self.completeRecordingIfReady()
                }
            }
            return
        case .failed(let detail):
            let partial = recordingURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
            resetRecording()
            notify(detail + (partial ? " An unfinished file may remain in Movies/Frames." : ""), error: true)
            return
        case .saved:
            break
        }
        let url = recordingURL
        let duration = recordingOutput.map { CMTimeGetSeconds($0.recordedDuration) }
        let warning = interruption
        resetRecording()
        if let url, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 {
            lastCapture = url
            library.add(url: url, kind: .recording, duration: duration)
            notify(warning.map { "Recording saved, but capture was interrupted: \($0)" }
                   ?? "Recording saved to Movies/Frames.", error: warning != nil)
        } else {
            notify("No video was saved. Try recording for a few seconds before stopping.", error: true)
        }
    }

    private func resetRecording() {
        SCContentSharingPicker.shared.isActive = false
        usesSystemPicker = false
        stream = nil
        recordingOutput = nil
        recordingURL = nil
        recordingStartedAt = nil
        sessionID = nil
        completion = RecordingCompletion()
        stopInProgress = false
        finalizationWatchdog?.cancel()
        finalizationWatchdog = nil
        interruption = nil
        phase = .idle
    }

    private func notify(_ text: String, error: Bool = false) {
        message = text
        isError = error
    }

    private func hidePanel() {
        // Hide our gallery too, so its capture thumbnails don't leak into a new shot.
        for window in NSApplication.shared.windows where window.isVisible { window.orderOut(nil) }
    }

    func openFolder(_ kind: CaptureKind) {
        let url = files.directory(for: kind)
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            NSWorkspace.shared.open(url)
        } catch { notify(error.localizedDescription, error: true) }
    }

    func openPermissions() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
        NSWorkspace.shared.open(url)
    }
}

extension CaptureController: SCContentSharingPickerObserver {
    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker,
                                         didCancelFor stream: SCStream?) {
        Task { @MainActor in
            guard self.phase == .selecting, self.usesSystemPicker else { return }
            self.resetRecording()
            self.notify("Recording cancelled.")
        }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker,
                                         didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in
            guard self.usesSystemPicker else { return }
            await self.startRecording(filter: filter)
        }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in
            guard self.phase == .selecting, self.usesSystemPicker else { return }
            self.resetRecording()
            self.notify("Couldn't open the recording picker: \(error.localizedDescription)", error: true)
        }
    }
}

extension CaptureController: SCRecordingOutputDelegate {
    nonisolated func recordingOutputDidStartRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in
            guard recordingOutput === self.recordingOutput, self.phase == .starting else { return }
            self.recordingStartedAt = Date()
            self.phase = .recording
            self.notify("Recording. Press ⌥⌘5 or use Stop & save to finish.")
        }
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in await self.finishRecording(recordingOutput) }
    }

    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: any Error) {
        Task { @MainActor in
            guard recordingOutput === self.recordingOutput else { return }
            await self.failRecording("Recording failed: \(error.localizedDescription)")
        }
    }
}

extension CaptureController: SCStreamDelegate {
    nonisolated func stream(_ stream: SCStream, didStopWithError error: any Error) {
        Task { @MainActor in
            guard stream === self.stream else { return }
            self.phase = .stopping
            self.completion.streamStopped = true
            let nsError = error as NSError
            if nsError.domain != SCStreamErrorDomain || nsError.code != SCStreamError.userStopped.rawValue {
                self.interruption = error.localizedDescription
            }
            // SCRecordingOutput's finish/failure callback determines whether the file was saved.
            self.completeRecordingIfReady()
        }
    }
}
