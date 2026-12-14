import Carbon
import Combine
import Foundation

/// Registered shortcuts consume only Option+comma/period, without keyboard monitoring.
final class GlobalHotKeys: ObservableObject {
    @Published private(set) var enabled = false
    @Published private(set) var error: String?
    private var handler: EventHandlerRef?
    private var keys: [EventHotKeyRef] = []
    private let action: (Int) -> Void
    private static let signature: OSType = 0x48574252

    init(action: @escaping (Int) -> Void) {
        self.action = action
        if (UserDefaults.standard.object(forKey: "globalShortcutsEnabled") as? Bool) ?? true {
            setEnabled(true)
        }
    }

    func setEnabled(_ value: Bool) {
        stop()
        error = nil
        UserDefaults.standard.set(value, forKey: "globalShortcutsEnabled")
        guard value else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context -> OSStatus in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                          nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier)
            guard result == noErr, identifier.signature == GlobalHotKeys.signature else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<GlobalHotKeys>.fromOpaque(context).takeUnretainedValue()
            owner.action(identifier.id == 1 ? -1 : 1)
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { failed(status); return }
        for (index, keyCode) in [kVK_ANSI_Comma, kVK_ANSI_Period].enumerated() {
            var key: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(index + 1))
            let result = RegisterEventHotKey(UInt32(keyCode), UInt32(optionKey), id, GetApplicationEventTarget(), 0, &key)
            guard result == noErr, let key else { failed(result); return }
            keys.append(key)
        }
        enabled = true
    }

    private func failed(_ status: OSStatus) {
        stop()
        error = "Could not register shortcuts (\(status)). Another app may be using them."
    }

    func stop() {
        keys.forEach { UnregisterEventHotKey($0) }
        keys.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
        enabled = false
    }

    deinit { stop() }
}
