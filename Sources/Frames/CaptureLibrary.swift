import AppKit
import CaptureCore
import Combine
@preconcurrency import QuickLookThumbnailing
import SwiftUI

@MainActor
final class CaptureLibrary: ObservableObject {
    @Published private(set) var records: [CaptureRecord] = []
    @Published private(set) var error: String?
    private let history: CaptureHistory
    private var window: NSWindow?

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        history = CaptureHistory(manifest: home.appendingPathComponent("Library/Application Support/Frames/captures.json"))
        do { records = try history.load() }
        catch { self.error = "Couldn't load recent captures: \(error.localizedDescription)" }
    }

    func add(url: URL, kind: CaptureKind, duration: Double? = nil) {
        records = history.normalized([CaptureRecord(url: url, kind: kind, duration: duration)] + records)
        persist()
    }

    func refresh() { records = history.normalized(records) }

    func clear() {
        records = []
        persist() // Clear metadata only. Never delete the underlying captures.
    }

    private func persist() {
        do { try history.save(records); error = nil }
        catch { self.error = "Capture files are safe, but recent history couldn't be saved: \(error.localizedDescription)" }
    }

    func showAll() {
        refresh()
        if window == nil {
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 740, height: 520),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Frames — Recent captures"
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 480, height: 320)
            window.contentViewController = NSHostingController(rootView: CaptureLibraryView(library: self))
            window.center()
            self.window = window
        }
        NSApplication.shared.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct RecentCaptures: View {
    @ObservedObject var library: CaptureLibrary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("RECENT").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button("Show all") { library.showAll() }
                    .buttonStyle(.plain).foregroundStyle(.teal)
                    .disabled(library.records.isEmpty)
            }
            if library.records.isEmpty {
                Label("Your completed captures will appear here.", systemImage: "photo.on.rectangle.angled")
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 70)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
            } else {
                HStack(spacing: 8) {
                    ForEach(library.records.prefix(3)) { record in
                        CaptureCard(record: record, width: 120, height: 76)
                    }
                    Spacer(minLength: 0)
                }
                Text("Drag a capture into another app. Right-click for more.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if let error = library.error {
                Text(error).font(.caption2).foregroundStyle(.orange)
            }
        }
        .onAppear { library.refresh() }
    }
}

private struct CaptureLibraryView: View {
    @ObservedObject var library: CaptureLibrary
    @AppStorage("showRecentPreviews") private var showPreviews = true

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent captures").font(.title2.bold())
                Spacer()
                Toggle("Previews", isOn: $showPreviews).toggleStyle(.checkbox)
                Button("Refresh") { library.refresh() }
            }
            Text("The last 60 completed captures. Files stay in Pictures/Frames and Movies/Frames.")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180))], spacing: 16) {
                    ForEach(library.records) { record in
                        VStack(alignment: .leading, spacing: 6) {
                            CaptureCard(record: record, width: 180, height: 112)
                            Text(record.url.lastPathComponent).font(.caption).lineLimit(1)
                            Text(record.createdAt, style: .date).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if let error = library.error { Text(error).font(.caption).foregroundStyle(.orange) }
        }
        .padding(24)
        .frame(minWidth: 440, minHeight: 280)
    }
}

private struct CaptureCard: View {
    let record: CaptureRecord
    let width: CGFloat
    let height: CGFloat
    @AppStorage("showRecentPreviews") private var showPreviews = true
    @State private var image: NSImage?

    var body: some View {
        Button { NSWorkspace.shared.open(record.url) } label: {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 10).fill(.quaternary)
                if showPreviews, let image {
                    Image(nsImage: image).resizable().scaledToFit().frame(width: width, height: height)
                } else {
                    Image(systemName: record.kind == .recording ? "video" : "photo")
                        .font(.title2).foregroundStyle(.secondary)
                        .frame(width: width, height: height)
                }
                if record.kind == .recording {
                    Label(record.durationLabel ?? "Video", systemImage: "play.fill")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(4).foregroundStyle(.white)
                        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 5))
                        .padding(5)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .help(record.url.lastPathComponent)
        .accessibilityLabel("Open \(record.kind.rawValue.lowercased()) from \(record.createdAt.formatted())")
        .onDrag { NSItemProvider(contentsOf: record.url) ?? NSItemProvider() }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(record.url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([record.url]) }
            Button("Copy file") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.writeObjects([record.url as NSURL])
            }
        }
        .task(id: showPreviews) {
            image = nil
            guard showPreviews else { return }
            let request = QLThumbnailGenerator.Request(fileAt: record.url,
                size: CGSize(width: width, height: height), scale: 2, representationTypes: .thumbnail)
            if let thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request),
               !Task.isCancelled {
                image = thumbnail.nsImage
            }
        }
    }
}
