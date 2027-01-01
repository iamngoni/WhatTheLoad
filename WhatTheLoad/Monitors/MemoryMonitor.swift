import Foundation

@Observable
class MemoryMonitor {
    var current: MemoryMetrics?
    /// Bytes in use.
    var usage = SampleHistory()

    private var timer: Timer?
    private let totalMemory: UInt64 = {
        var size: UInt64 = 0
        var sizeLength = MemoryLayout<UInt64>.size
        sysctlbyname("hw.memsize", &size, &sizeLength, nil, 0)
        return size
    }()

    func start(interval: TimeInterval = 2.0) {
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
        usage.add(Double(metrics.used), at: metrics.timestamp)
    }

    private func fetchMetrics() -> MemoryMetrics? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)

        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { pointer in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, pointer, &count)
            }
        }

        guard result == KERN_SUCCESS else { return nil }

        let pageSize = UInt64(vm_kernel_page_size)
        let appPages = Int64(stats.internal_page_count) - Int64(stats.purgeable_count)

        return MemoryMetrics(
            timestamp: Date(),
            apps: UInt64(max(0, appPages)) * pageSize,
            wired: UInt64(stats.wire_count) * pageSize,
            compressed: UInt64(stats.compressor_page_count) * pageSize,
            total: totalMemory,
            pressure: readPressure(),
            swapUsed: readSwapUsed()
        )
    }

    /// The same level that Activity Monitor's pressure graph follows.
    private func readPressure() -> MemoryPressure {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return .normal }
        switch level {
        case 4: return .critical
        case 2: return .warning
        default: return .normal
        }
    }

    private func readSwapUsed() -> UInt64 {
        var swap = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &swap, &size, nil, 0) == 0 else { return 0 }
        return swap.xsu_used
    }
}
