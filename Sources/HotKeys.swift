import Carbon.HIToolbox

/// System-wide ⌃⌥ shortcuts. Works without any accessibility permission.
enum HotKeys {
    /// The checks press them themselves, and leave the real keys to the real app.
    static var listens = true
    static func press(_ id: UInt32) { handlers[id]?() }
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var refs: [EventHotKeyRef?] = []

    static func install(_ keys: [(code: Int, action: () -> Void)]) {
        for (i, key) in keys.enumerated() { handlers[UInt32(i + 1)] = key.action }
        guard listens else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            HotKeys.handlers[id.id]?()
            return noErr
        }, 1, &spec, nil, nil)
        for (i, key) in keys.enumerated() {
            let id = UInt32(i + 1)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(UInt32(key.code), UInt32(controlKey | optionKey),
                                             EventHotKeyID(signature: 0x5354_4D52, id: id), // 'STMR'
                                             GetApplicationEventTarget(), 0, &ref)
            if status != noErr { NSLog("Hot key %d unavailable (%d)", key.code, status) }
            refs.append(ref)
        }
    }
}
