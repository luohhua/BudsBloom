import Foundation

enum ListeningPolicy {
    static func reduced(_ original:Float) -> Float? {
        guard original.isFinite, original > 0.025, original <= 1 else { return nil }
        return min(0.15, original * 0.3)
    }
    static func restoreVolume(current:Float, applied:Float, original:Float) -> Bool {
        applied < original && abs(current - applied) < 0.001
    }

    enum InputAction:Equatable { case idle, keep, switchToBuiltIn, missing }
    static func protection(enabled:Bool, bluetoothOutput:Bool, bluetoothMic:Bool, builtInAvailable:Bool) -> InputAction {
        guard enabled, bluetoothOutput else { return .idle }
        guard bluetoothMic else { return .keep }
        return builtInAvailable ? .switchToBuiltIn : .missing
    }
}
