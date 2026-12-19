import Carbon.HIToolbox
import TenderDomain

public enum HotkeyError: Error, Equatable {
    case handlerInstallFailed(OSStatus)
    case registrationFailed(KeyChord, OSStatus)
}

@MainActor
public final class CarbonHotkeys: HotkeyPort {
    private static let signature: OSType = 0x544E_4452

    private var handler: EventHandlerRef?
    private var registrations: [EventHotKeyRef] = []
    private var actions: [UInt32: @MainActor () async -> Void] = [:]

    public init() {}

    public func register(_ chord: KeyChord, action: @escaping @MainActor () async -> Void) throws {
        try installHandlerIfNeeded()
        let id = UInt32(actions.count + 1)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(KeyCodes.virtualKey(for: chord.key)),
            CarbonModifiers.mask(for: chord.modifiers),
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else {
            throw HotkeyError.registrationFailed(chord, status)
        }
        registrations.append(reference)
        actions[id] = action
    }

    public func unregisterAll() {
        registrations.forEach { UnregisterEventHotKey($0) }
        registrations = []
        actions = [:]
        if let handler {
            RemoveEventHandler(handler)
        }
        handler = nil
    }

    private func fire(_ id: UInt32) {
        guard let action = actions[id] else {
            return
        }
        Task { await action() }
    }

    private func installHandlerIfNeeded() throws {
        guard handler == nil else {
            return
        }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else {
                    return OSStatus(eventNotHandledErr)
                }
                var hotkeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotkeyID
                )
                guard status == noErr, hotkeyID.signature == CarbonHotkeys.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                let hotkeys = Unmanaged<CarbonHotkeys>.fromOpaque(userData).takeUnretainedValue()
                MainActor.assumeIsolated { hotkeys.fire(hotkeyID.id) }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
        guard status == noErr else {
            throw HotkeyError.handlerInstallFailed(status)
        }
    }
}
