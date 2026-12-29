import Foundation
import IOKit.ps

public struct ThermalBatterySnapshot: Sendable, Hashable {
    public let thermalState: ProcessInfo.ThermalState
    public let batteryPercent: Int?
    public let isCharging: Bool?

    public init(thermalState: ProcessInfo.ThermalState, batteryPercent: Int?, isCharging: Bool?) {
        self.thermalState = thermalState
        self.batteryPercent = batteryPercent
        self.isCharging = isCharging
    }
}

public struct ThermalBatteryReader: Sendable {
    public init() {}

    public func read() -> ThermalBatterySnapshot {
        let thermal = ProcessInfo.processInfo.thermalState
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return ThermalBatterySnapshot(thermalState: thermal, batteryPercent: nil, isCharging: nil)
        }

        for ps in list {
            if let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
               let type = desc[kIOPSTypeKey] as? String,
               type == kIOPSInternalBatteryType {
                let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
                let maxCap = desc[kIOPSMaxCapacityKey] as? Int ?? 100
                let pct = maxCap > 0 ? min(100, max(0, Int(Double(current) / Double(maxCap) * 100.0))) : 0
                let charging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
                return ThermalBatterySnapshot(thermalState: thermal, batteryPercent: pct, isCharging: charging)
            }
        }

        return ThermalBatterySnapshot(thermalState: thermal, batteryPercent: nil, isCharging: nil)
    }
}
