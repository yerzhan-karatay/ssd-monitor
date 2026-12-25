import Foundation
import Darwin

struct Disk {
    let free: UInt64
    let total: UInt64

    static func read() -> Disk? {
        var fs = statfs()
        // Use filesystem blocks directly. Do not add macOS's purgeable estimate.
        guard statfs("/System/Volumes/Data", &fs) == 0, fs.f_blocks > 0 else { return nil }
        let unit = UInt64(fs.f_bsize)
        return Disk(free: UInt64(fs.f_bavail) * unit, total: UInt64(fs.f_blocks) * unit)
    }

    static func gb(_ bytes: UInt64) -> String {
        compact(Double(bytes) / 1e9) + "GB"
    }
    var percent: Double { 100 * Double(free) / Double(total) }
}

struct Ticks {
    let user, system, idle, nice: UInt32
    static func read() -> Ticks? {
        var value = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: value) / 4)
        let capacity = Int(count)
        let result = withUnsafeMutablePointer(to: &value) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = value.cpu_ticks
        return Ticks(user: t.0, system: t.1, idle: t.2, nice: t.3)
    }
    func busy(since old: Ticks) -> Double? {
        let work = UInt64(user &- old.user) + UInt64(system &- old.system) + UInt64(nice &- old.nice)
        let all = work + UInt64(idle &- old.idle)
        return all == 0 ? nil : 100 * Double(work) / Double(all)
    }
}

func compact(_ value: Double) -> String {
    if value > 0 && value < 0.05 { return "<0.1" }
    let tenths = Int((value * 10).rounded())
    if value >= 10 { return String(Int(value.rounded())) }
    if tenths % 10 == 0 { return String(tenths / 10) }
    return "\(tenths / 10).\(tenths % 10)"
}

struct Memory {
    let used: Double
    let total: Double
    let compressed: Double
    var percent: Int { min(100, Int((100 * used / total).rounded())) }
}

func ram() -> Memory? {
    var vm = vm_statistics64_data_t()
    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / 4)
    let capacity = Int(count)
    let result = withUnsafeMutablePointer(to: &vm) {
        $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
            host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
        }
    }
    guard result == KERN_SUCCESS else { return nil }
    let pages = UInt64(vm.active_count) + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)
    let gib = Double(1 << 30)
    let page = Double(vm_page_size) / gib
    return Memory(used: Double(pages) * page,
                  total: Double(ProcessInfo.processInfo.physicalMemory) / gib,
                  compressed: Double(vm.compressor_page_count) * page)
}

enum Pressure: Int {
    case unknown = 0, normal = 1, warning = 2, critical = 4
    static func read() -> Pressure {
        var raw: Int32 = 0
        var size = MemoryLayout.size(ofValue: raw)
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &raw, &size, nil, 0) == 0 else { return .unknown }
        return Pressure(rawValue: Int(raw)) ?? .unknown
    }
}

func swap() -> String {
    var info = xsw_usage()
    var size = MemoryLayout.size(ofValue: info)
    guard sysctlbyname("vm.swapusage", &info, &size, nil, 0) == 0 else { return "Unavailable" }
    return Disk.gb(info.xsu_used)
}

import IOKit

// Read a single driver counter, without spawning ioreg or polling the entire registry.
func gpuLoad() -> Int? {
    let gpu = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    guard gpu != IO_OBJECT_NULL else { return nil }
    defer { IOObjectRelease(gpu) }
    guard let counters = IORegistryEntryCreateCFProperty(gpu, "PerformanceStatistics" as CFString,
        kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSDictionary,
        let value = counters["Device Utilization %"] as? NSNumber,
        (0...100).contains(value.intValue) else { return nil }
    return value.intValue
}
