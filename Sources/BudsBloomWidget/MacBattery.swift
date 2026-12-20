import Foundation
import IOKit.ps

struct MacBattery {
    let percent: Int
    let charging: Bool
    let pluggedIn: Bool

    static func current() -> MacBattery? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let now = info[kIOPSCurrentCapacityKey] as? Int,
                  let max = info[kIOPSMaxCapacityKey] as? Int,
                  max > 0, (0...max).contains(now) else { continue }
            return MacBattery(percent: Int((100 * Double(now) / Double(max)).rounded()),
                              charging: info[kIOPSIsChargingKey] as? Bool == true,
                              pluggedIn: info[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }
}
