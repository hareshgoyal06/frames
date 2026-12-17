import AppKit
import CaptureCore

struct ScreenSelection: Sendable {
    let displayID: CGDirectDisplayID
    let sourceRect: CGRect
}

/// Transparent, display-local overlays. No screen image is captured while selecting.
@MainActor
final class ScreenSelector: NSObject {
    enum Mode { case area, display }
    private var windows: [NSWindow] = []
    private var continuation: CheckedContinuation<ScreenSelection?, Never>?

    func select(_ mode: Mode) async -> ScreenSelection? {
        guard continuation == nil else { return nil }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged),
                name: NSApplication.didChangeScreenParametersNotification, object: nil)
            NSApplication.shared.activate()
            for screen in NSScreen.screens {
                guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { continue }
                let window = SelectionWindow(contentRect: screen.frame, styleMask: .borderless,
                    backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.isOpaque = false
                window.backgroundColor = .clear
                window.hasShadow = false
                window.level = .screenSaver
                window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size), mode: mode)
                view.selected = { [weak self] rect in
                    let selection = rect.flatMap { CaptureGeometry.sourceRect(from: $0, in: screen.frame.size) }
                        .map { ScreenSelection(displayID: number.uint32Value, sourceRect: $0) }
                    self?.finish(selection)
                }
                window.contentView = view
                window.makeFirstResponder(view)
                windows.append(window)
                window.orderFrontRegardless()
            }
            guard !windows.isEmpty else { finish(nil); return }
            let active = windows.first { $0.frame.contains(NSEvent.mouseLocation) } ?? windows[0]
            active.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func displaysChanged() { finish(nil) }

    private func finish(_ selection: ScreenSelection?) {
        NotificationCenter.default.removeObserver(self)
        for window in windows { window.orderOut(nil); window.close() }
        windows.removeAll()
        let continuation = continuation
        self.continuation = nil
        continuation?.resume(returning: selection)
    }
}

private final class SelectionWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

@MainActor
private final class SelectionView: NSView {
    let mode: ScreenSelector.Mode
    var selected: ((CGRect?) -> Void)?
    private var start: CGPoint?
    private var selection: CGRect?
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(frame: CGRect, mode: ScreenSelector.Mode) {
        self.mode = mode
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { nil }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        start = convert(event.locationInWindow, from: nil)
        if mode == .display { return }
        selection = nil
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let end = convert(event.locationInWindow, from: nil)
        selection = CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
            width: abs(end.x - start.x), height: abs(end.y - start.y)).intersection(bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        if mode == .display { selected?(bounds); return }
        mouseDragged(with: event)
        if let selection, selection.width >= 8, selection.height >= 8 { selected?(selection) }
        else { start = nil; selection = nil; needsDisplay = true }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { selected?(nil) } else { super.keyDown(with: event) }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.38).setFill()
        bounds.fill()
        if let selection, !selection.isEmpty {
            NSColor.clear.setFill()
            selection.fill(using: .copy)
            NSColor.systemTeal.setStroke()
            let border = NSBezierPath(rect: selection.insetBy(dx: 1, dy: 1))
            border.lineWidth = 2
            border.stroke()
        }
        let text = mode == .area
            ? "Drag an area to record • Release to start • Esc to cancel"
            : "Click the screen to capture • Esc to cancel"
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 17, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let label = NSAttributedString(string: text, attributes: attributes)
        let size = label.size()
        let origin = CGPoint(x: max(12, (bounds.width - size.width) / 2), y: bounds.height - 110)
        NSColor.black.withAlphaComponent(0.8).setFill()
        NSBezierPath(roundedRect: CGRect(origin: origin, size: size).insetBy(dx: -16, dy: -12),
                     xRadius: 12, yRadius: 12).fill()
        label.draw(at: origin)
    }
}
