import Carbon

/// Register only two explicit shortcuts; no keyboard monitoring or Accessibility access.
@MainActor
final class HotKeys {
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private var action: ((UInt32) -> Void)?

    func register(action: @escaping (UInt32) -> Void) -> Bool {
        self.action = action
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard result == noErr else { return result }
            let keys = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
            // Carbon application event handlers execute on the main thread.
            MainActor.assumeIsolated { keys.action?(id.id) }
            return noErr
        }, 1, &event, pointer, &handler)
        guard status == noErr else { return false }
        var succeeded = true
        for (key, id) in [(kVK_ANSI_3, UInt32(1)), (kVK_ANSI_5, UInt32(2))] {
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(UInt32(key), UInt32(cmdKey | optionKey),
                EventHotKeyID(signature: 0x46524D53, id: id), GetApplicationEventTarget(), 0, &ref)
            if result == noErr, let ref { refs.append(ref) } else { succeeded = false }
        }
        return succeeded
    }

    // Retained for the application lifetime; the OS releases registrations on exit.
}
