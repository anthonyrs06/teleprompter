import Carbon.HIToolbox
import Foundation

enum GlobalHotkeyAction: UInt32, CaseIterable, Sendable {
    case togglePlayPause = 1
    case speedUp = 2
    case speedDown = 3
    case nudgeBackLine = 4
    case nudgeForwardLine = 5
    case resetToTop = 6
    case toggleGhostMode = 7
    case toggleHUD = 8
    case nudgeBackPage = 9
    case nudgeForwardPage = 10

    var keyCode: UInt32 {
        switch self {
        case .togglePlayPause: return UInt32(kVK_Space)
        case .speedUp: return UInt32(kVK_UpArrow)
        case .speedDown: return UInt32(kVK_DownArrow)
        case .nudgeBackLine, .nudgeBackPage: return UInt32(kVK_LeftArrow)
        case .nudgeForwardLine, .nudgeForwardPage: return UInt32(kVK_RightArrow)
        case .resetToTop: return UInt32(kVK_ANSI_R)
        case .toggleGhostMode: return UInt32(kVK_ANSI_G)
        case .toggleHUD: return UInt32(kVK_ANSI_H)
        }
    }

    /// Option alone for everyday single-line nudges; Option+Shift for page jumps.
    /// Plain arrow keys are never registered, so Google Slides keeps them for slide navigation.
    var modifiers: UInt32 {
        switch self {
        case .nudgeBackPage, .nudgeForwardPage:
            return UInt32(optionKey | shiftKey)
        default:
            return UInt32(optionKey)
        }
    }
}

@MainActor
final class GlobalHotkeyManager {
    private static let signature: OSType = 0x5450_524D // 'TPRM'

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private let onAction: @MainActor (GlobalHotkeyAction) -> Void

    init(onAction: @escaping @MainActor (GlobalHotkeyAction) -> Void) {
        self.onAction = onAction
    }

    func register() {
        unregister()

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr, hotKeyID.signature == GlobalHotkeyManager.signature else {
                return OSStatus(eventNotHandledErr)
            }
            guard let action = GlobalHotkeyAction(rawValue: hotKeyID.id) else {
                return OSStatus(eventNotHandledErr)
            }
            let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            Task { @MainActor in
                manager.dispatch(action)
            }
            return noErr
        }

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            userData,
            &eventHandlerRef
        )
        guard installStatus == noErr else { return }

        for action in GlobalHotkeyAction.allCases {
            var hotKeyRef: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.rawValue)
            let status = RegisterEventHotKey(
                action.keyCode,
                action.modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            if status == noErr, let hotKeyRef {
                hotKeyRefs.append(hotKeyRef)
            }
        }
    }

    func unregister() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func dispatch(_ action: GlobalHotkeyAction) {
        onAction(action)
    }
}
