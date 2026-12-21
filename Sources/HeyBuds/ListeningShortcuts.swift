import Carbon.HIToolbox

// Register only our two combinations. No keyboard monitoring or accessibility permission.
@MainActor final class ListeningShortcuts {
    enum Action:UInt32,CaseIterable {
        case listen=1, protect
        var key:Int { self == .listen ? kVK_ANSI_L : kVK_ANSI_B }
        var label:String { self == .listen ? "⌃⇧⌘L" : "⌃⇧⌘B" }
    }
    nonisolated private static let signature:OSType=0x42424C4D
    private var handler:EventHandlerRef?
    private var keys:[EventHotKeyRef]=[]
    private var callback:((Action)->Void)?

    func install(_ callback:@escaping (Action)->Void) -> [Action] {
        stop()
        self.callback=callback
        var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let result=InstallEventHandler(GetApplicationEventTarget(),{ _,event,context in
            guard let event,let context else { return OSStatus(eventNotHandledErr) }
            var id=EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),
                                    nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr,
                  id.signature == ListeningShortcuts.signature, let action=Action(rawValue:id.id)
            else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                Unmanaged<ListeningShortcuts>.fromOpaque(context).takeUnretainedValue().callback?(action)
            }
            return noErr
        },1,&spec,Unmanaged.passUnretained(self).toOpaque(),&handler)
        guard result == noErr else { return Action.allCases }
        let modifiers=UInt32(controlKey | shiftKey | cmdKey)
        var symbolic:Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&symbolic) == noErr,
              let reserved=symbolic?.takeRetainedValue() as? [[String:Any]] else { return Action.allCases }
        return Action.allCases.filter { action in
            if reserved.contains(where: {
                $0["kHISymbolicHotKeyEnabled"] as? Bool == true &&
                $0["kHISymbolicHotKeyCode"] as? Int == action.key &&
                $0["kHISymbolicHotKeyModifiers"] as? UInt32 == modifiers
            }) { return true }
            var ref:EventHotKeyRef?
            let id=EventHotKeyID(signature:Self.signature,id:action.rawValue)
            guard RegisterEventHotKey(UInt32(action.key),modifiers,id,
                                      GetApplicationEventTarget(),0,&ref) == noErr, let ref else { return true }
            keys.append(ref)
            return false
        }
    }
    func stop() {
        keys.forEach { UnregisterEventHotKey($0) }
        keys.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler=nil
        callback=nil
    }
}
