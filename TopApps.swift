import AppKit
import SwiftUI

struct TaskUsage {
    let parent: pid_t
    let start: UInt64
    let ticks: UInt64
    let bytes: UInt64
}

struct AppTotal {
    var cpu = 0.0
    var bytes: UInt64 = 0
}

struct Snapshot {
    let time: UInt64
    let tasks: [pid_t: TaskUsage]

    static func read() -> Snapshot {
        let uid = getuid()
        let stride = MemoryLayout<pid_t>.stride
        let estimate = Int(proc_listpids(UInt32(PROC_UID_ONLY), uid, nil, 0))
        var ids = [pid_t](repeating: 0, count: max(256, estimate / stride + 64))
        let capacity = Int32(ids.count * stride)
        let length = proc_listpids(UInt32(PROC_UID_ONLY), uid, &ids, capacity)
        var tasks = [pid_t: TaskUsage]()
        let stamp = mach_absolute_time()
        for pid in ids.prefix(max(0, Int(length) / stride)) where pid > 0 {
            var info = proc_bsdshortinfo()
            let size = Int32(MemoryLayout.size(ofValue: info))
            guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size,
                  info.pbsi_uid == uid else { continue }
            var usage = rusage_info_v2()
            let result = withUnsafeMutablePointer(to: &usage) { pointer in
                pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
                }
            }
            guard result == 0 else { continue }
            tasks[pid] = TaskUsage(parent: pid_t(info.pbsi_ppid), start: usage.ri_proc_start_abstime,
                                   ticks: usage.ri_user_time + usage.ri_system_time,
                                   bytes: usage.ri_phys_footprint)
        }
        return Snapshot(time: stamp, tasks: tasks)
    }

    func totals(since previous: Snapshot?, owners: [pid_t: String], cores: Int) -> [String: AppTotal] {
        var result = [String: AppTotal]()
        for (pid, usage) in tasks {
            var ancestor = pid
            // Stop at the nearest recognized app. Never attribute orphan daemons to launchd.
            for _ in 0..<32 {
                if let owner = owners[ancestor] {
                    result[owner, default: AppTotal()].bytes += usage.bytes
                    if let previous, time > previous.time, let old = previous.tasks[pid],
                       usage.start == old.start, usage.ticks >= old.ticks {
                        // Both proc_pid_rusage and mach_absolute_time use absolute clock ticks.
                        result[owner, default: AppTotal()].cpu += 100 * Double(usage.ticks - old.ticks)
                            / Double(time - previous.time) / Double(cores)
                    }
                    break
                }
                guard let parent = tasks[ancestor]?.parent, parent > 1, parent != ancestor else { break }
                ancestor = parent
            }
        }
        return result
    }
}

struct AppRow {
    let name: String
    let icon: NSImage?
    let value: String
    let fraction: Double
}

final class Rankings: ObservableObject {
    @Published private(set) var cpu: [AppRow] = []
    @Published private(set) var ram: [AppRow] = []
    @Published var byRAM = false
    @Published private(set) var ready = false
    private var sampling: Task<Void, Never>?
    private var icons: [String: NSImage] = [:]
    private(set) var polls = 0

    func start() {
        stop()
        sampling = Task { @MainActor [weak self] in
            var previous: Snapshot?
            while !Task.isCancelled {
                let current = await Task.detached(priority: .utility) { Snapshot.read() }.value
                guard !Task.isCancelled, let self else { return }
                self.update(current, since: previous)
                let delay: UInt64 = previous == nil ? 600_000_000 : 2_000_000_000
                previous = current
                try? await Task.sleep(nanoseconds: delay)
            }
        }
    }

    func stop() {
        sampling?.cancel()
        sampling = nil
        icons.removeAll()
        cpu = []
        ram = []
        ready = false
    }

    func update(_ current: Snapshot, since old: Snapshot?) {
        polls += 1
        var owners = [pid_t: String]()
        var apps = [String: NSRunningApplication]()
        for app in NSWorkspace.shared.runningApplications {
            guard let url = app.bundleURL, url.pathExtension == "app",
                  app.activationPolicy != .prohibited, !app.isTerminated,
                  !url.path.contains(".app/Contents/") else { continue }
            let id = app.bundleIdentifier ?? url.path
            owners[app.processIdentifier] = id
            apps[id] = app
        }
        let totals = current.totals(since: old, owners: owners, cores: ProcessInfo.processInfo.activeProcessorCount)
        var keep = [String: NSImage]()
        func rows(cpu: Bool) -> [AppRow] {
            func value(_ t: AppTotal) -> Double { cpu ? min(t.cpu, 100) : Double(t.bytes) }
            let top = totals.sorted {
                let a = value($0.value), b = value($1.value)
                return a == b ? $0.key < $1.key : a > b
            }.prefix(5)
            let peak = top.first.map { value($0.value) } ?? 0
            return top.compactMap { id, t in
                guard let app = apps[id], let name = app.localizedName else { return nil }
                let icon = keep[id] ?? icons[id] ?? app.icon
                keep[id] = icon
                let label = cpu ? compact(value(t)) + "%" :
                    (t.bytes >= 1_000_000_000 ? Disk.gb(t.bytes) : compact(Double(t.bytes) / 1e6) + "MB")
                return AppRow(name: name, icon: icon, value: label, fraction: peak > 0 ? value(t) / peak : 0)
            }
        }
        ram = rows(cpu: false)
        if old != nil { cpu = rows(cpu: true); ready = true }
        icons = keep
    }
}

struct TopApps: View {
    @ObservedObject var rankings: Rankings
    private var byRAM: Bool { rankings.byRAM }
    var body: some View {
        let rows = byRAM ? rankings.ram : rankings.cpu
        VStack(spacing: 6) {
            HStack {
                Text("Top apps").font(.headline)
                Spacer()
                Picker("Rank by", selection: $rankings.byRAM) {
                    Text("CPU").tag(false)
                    Text("RAM").tag(true)
                }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width: 116)
            }
            VStack(spacing: 3) {
                ForEach(rows.indices, id: \.self) { i in
                    let row = rows[i]
                    HStack(spacing: 7) {
                        if let icon = row.icon {
                            Image(nsImage: icon).resizable().frame(width: 16, height: 16).accessibilityHidden(true)
                        } else { Image(systemName: "app").frame(width: 16) }
                        Text(row.name).lineLimit(1).truncationMode(.tail).help(row.name)
                        Spacer(minLength: 0)
                        Capsule().fill(.secondary.opacity(0.12)).frame(width: 50, height: 4)
                            .overlay(alignment: .leading) {
                                Capsule().fill(byRAM ? Color.indigo : Color.teal)
                                    .frame(width: 50 * row.fraction, height: 4)
                            }.accessibilityHidden(true)
                        Text(row.value).frame(width: 57, alignment: .trailing)
                    }.font(.callout).frame(height: 18).accessibilityElement(children: .combine)
                }
            }.frame(height: 102, alignment: .top)
            .overlay {
                if rows.isEmpty {
                    Text(rankings.ready ? "No app data available" : "Measuring…").foregroundStyle(.secondary)
                }
            }
        }.help(byRAM ? "Estimated app memory footprint, including helpers" : "Share of total CPU capacity, including helpers")
    }
}
