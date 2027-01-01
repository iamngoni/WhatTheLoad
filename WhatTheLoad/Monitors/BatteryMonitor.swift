import Foundation
import IOKit.ps
import IOKit

@Observable
class BatteryMonitor {
    var current: BatteryMetrics?

    private var timer: Timer?

    func start(interval: TimeInterval = 10.0) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.update()
        }
        update()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func update() {
        guard let metrics = fetchMetrics() else { return }

        current = metrics
    }

    private func fetchMetrics() -> BatteryMetrics? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return nil
        }

        var batteryInfo: [String: Any]?

        for source in sources {
            if let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
               let type = info[kIOPSTypeKey] as? String,
               type == kIOPSInternalBatteryType {
                batteryInfo = info
                break
            }
        }

        guard let info = batteryInfo else { return nil }

        let currentCapacity = info[kIOPSCurrentCapacityKey] as? Int ?? 0
        let isCharging = (info[kIOPSIsChargingKey] as? Bool) ?? false
        let timeToEmpty = info[kIOPSTimeToEmptyKey] as? Int ?? -1
        let timeToFull = info[kIOPSTimeToFullChargeKey] as? Int ?? -1
        let powerSource = (info[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue ? PowerSource.ac : PowerSource.battery

        let details = readDetails()

        let chargePercent = Double(currentCapacity)

        let timeEstimateMinutes = isCharging ? timeToFull : timeToEmpty

        return BatteryMetrics(
            timestamp: Date(),
            chargePercent: chargePercent,
            isCharging: isCharging,
            health: details.health,
            cycleCount: details.cycleCount,
            temperature: details.temperature,
            timeRemaining: timeEstimateMinutes > 0 ? TimeInterval(timeEstimateMinutes * 60) : nil,
            powerDraw: details.watts,
            powerSource: powerSource
        )
    }

    private struct Details {
        var health: Double?
        var cycleCount: Int?
        var temperature: Double?
        var watts: Double?
    }

    private func readDetails() -> Details {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return Details() }
        defer { IOObjectRelease(service) }

        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        // Newer systems keep the capacities in a dictionary of their own.
        let data = property("BatteryData") as? [String: Any]
        func number(_ key: String) -> NSNumber? {
            (property(key) as? NSNumber) ?? (data?[key] as? NSNumber)
        }

        var details = Details(cycleCount: number("CycleCount")?.intValue)
        // "MaxCapacity" is always 100 on Apple silicon; this matches System Settings.
        if let design = number("DesignCapacity")?.doubleValue, design > 0,
           let capacity = (number("NominalChargeCapacity") ?? number("AppleRawMaxCapacity"))?.doubleValue {
            details.health = min(100, capacity / design * 100)
        }
        if let hundredths = number("Temperature")?.doubleValue, (500...8500).contains(hundredths) {
            details.temperature = hundredths / 100
        }
        if let millivolts = number("Voltage")?.doubleValue, let milliamps = number("Amperage")?.int64Value {
            details.watts = abs(millivolts * Double(milliamps)) / 1_000_000
        }
        return details
    }
}
