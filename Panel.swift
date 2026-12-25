import SwiftUI
import ServiceManagement

final class Readings: ObservableObject {
    @Published var disk = Disk.read()
    @Published var memory = ram()
    @Published var gpu = gpuLoad()
    @Published var pressure = Pressure.read()
    @Published var swapUsed = swap()
    @Published var samples: [Double] = []
    @Published var login = SMAppService.mainApp.status
    private var previous = Ticks.read()
    var load: String { samples.last.map { "\(Int($0.rounded()))%" } ?? "—" }
    var usage: String { memory.map { "\($0.percent)%" } ?? "—" }
    var free: String { disk.map { Disk.gb($0.free) } ?? "—" }
    var description: String { "SSD free \(free) · CPU \(load) · RAM \(usage)" }

    func sample(reset: Bool = false) {
        disk = Disk.read()
        memory = ram()
        gpu = gpuLoad()
        pressure = Pressure.read()
        swapUsed = swap()
        let now = Ticks.read()
        if reset {
            samples = []
        } else if let previous, let value = now?.busy(since: previous) {
            samples = Array((samples + [value]).suffix(30))
        }
        previous = now
    }
}

struct History: View {
    let values: [Double]
    var body: some View {
        Canvas { ctx, size in
            let w = size.width / 30
            for i in 0..<30 {
                let x = CGFloat(i) * w
                let rect = CGRect(x: x, y: 0, width: w - 2, height: size.height)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(.secondary.opacity(0.09)))
                let index = i - 30 + values.count
                guard index >= 0 else { continue }
                let height = max(2, size.height * values[index] / 100)
                let bar = CGRect(x: x, y: size.height - height, width: w - 2, height: height)
                ctx.fill(Path(roundedRect: bar, cornerRadius: 2), with: .color(.teal))
            }
        }.frame(height: 24).accessibilityHidden(true)
    }
}

struct Panel: View {
    @ObservedObject var data: Readings
    let rankings: Rankings
    let dismiss: () -> Void
    let toggleLogin: () -> Void
    let openActivity: () -> Void
    var uptime: String {
        let minutes = Int(ProcessInfo.processInfo.systemUptime) / 60
        let days = minutes / 1440
        return (days > 0 ? "\(days)d " : "") + "\(minutes / 60 % 24)h \(minutes % 60)m"
    }
    var pressureColor: Color {
        switch data.pressure {
        case .normal: .green
        case .warning: .orange
        case .critical: .red
        case .unknown: .secondary
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Internal SSD", systemImage: "internaldrive").font(.headline)
                Spacer()
                Text(data.free + " free").font(.headline)
                Button(action: dismiss) {
                    Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary)
                }.buttonStyle(.plain).accessibilityLabel("Close panel").help("Close (Esc)")
            }
            if let d = data.disk {
                ProgressView(value: 1 - d.percent / 100)
                    .tint(d.percent < 5 ? .orange : .accentColor)
                    .accessibilityLabel("Disk used")
                HStack {
                    Text("\(Disk.gb(d.total - d.free)) of \(Disk.gb(d.total)) used")
                    Spacer()
                    Text("\(compact(d.percent))% free")
                }.font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack(spacing: 12) {
                Label("CPU", systemImage: "cpu").font(.headline)
                History(values: data.samples).help("CPU usage over the last minute")
                Text(data.load).font(.headline).frame(width: 44, alignment: .trailing)
            }
            if let gpu = data.gpu {
                HStack(spacing: 12) {
                    Label("GPU", systemImage: "square.3.layers.3d").font(.headline)
                    ProgressView(value: Double(gpu), total: 100).tint(.indigo)
                        .accessibilityLabel("GPU utilization")
                    Text("\(gpu)%").font(.headline).frame(width: 44, alignment: .trailing)
                }
            }
            Divider()
            HStack {
                Label("RAM", systemImage: "memorychip").font(.headline)
                Spacer()
                if let m = data.memory {
                    Text("≈ \(compact(m.used)) / \(compact(m.total)) GiB").foregroundStyle(.secondary)
                }
                Text(data.usage).font(.headline)
            }.help("Estimated from active, wired and compressed memory")
            HStack {
                Text("Memory pressure")
                Spacer()
                Circle().fill(pressureColor).frame(width: 8, height: 8)
                Text(String(describing: data.pressure).capitalized)
            }
            HStack {
                Text("Swap \(data.swapUsed)")
                Spacer()
                if let m = data.memory { Text("Compressed \(compact(m.compressed)) GiB") }
            }.font(.caption).foregroundStyle(.secondary)
            Divider()
            TopApps(rankings: rankings)
            Divider()
            HStack {
                if data.login == .requiresApproval {
                    Button("Allow in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                } else {
                    Toggle("Start at login", isOn: Binding(get: { data.login == .enabled }, set: { _ in toggleLogin() }))
                        .toggleStyle(.switch).controlSize(.small)
                }
                Spacer()
                Text("Up " + uptime).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Activity Monitor", systemImage: "waveform.path.ecg", action: openActivity)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }
        .monospacedDigit().padding(16).frame(width: 316)
    }
}
