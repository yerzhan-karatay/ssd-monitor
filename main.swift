import AppKit
import SwiftUI
import ServiceManagement

// A single monochrome template follows the menu bar's light and dark appearance.
func strip(_ values: [String]) -> NSImage {
    let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
    let labels = values.map { NSAttributedString(string: $0, attributes: attributes) }
    // Reserve just two digits for percentages so a single-digit CPU load doesn't move RAM.
    let twoDigits = ceil(NSAttributedString(string: "00%", attributes: attributes).size().width)
    let widths = labels.enumerated().map { i, label in
        max(i == 0 ? 0 : twoDigits, ceil(label.size().width))
    }
    let size = NSSize(width: widths.reduce(CGFloat(60), +), height: 18)
    let symbols = ["internaldrive", "cpu", "memorychip"].map {
        NSImage(systemSymbolName: $0, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
    }
    let image = NSImage(size: size, flipped: false) { bounds in
        var x: CGFloat = 0
        for (i, label) in labels.enumerated() {
            if let icon = symbols[i] {
                let scale = min(15 / icon.size.width, 15 / icon.size.height)
                let w = icon.size.width * scale, h = icon.size.height * scale
                icon.draw(in: NSRect(x: x + (15 - w)/2, y: (18 - h)/2, width: w, height: h))
            }
            x += 16
            let s = label.size()
            label.draw(at: NSPoint(x: x, y: ((bounds.height - s.height) / 2).rounded()))
            x += widths[i] + 6
        }
        return true
    }
    image.isTemplate = true
    return image
}

func panelFrame(anchor: NSRect, visible: NSRect, size: NSSize) -> NSRect {
    let width = min(size.width, visible.width - 12)
    let top = min(anchor.minY, visible.maxY) - 5
    let height = min(size.height, top - visible.minY - 5)
    let x = min(max(anchor.midX - width / 2, visible.minX + 6), visible.maxX - width - 6)
    return NSRect(x: x.rounded(), y: top - height, width: width, height: height)
}

final class StatusPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}

final class Monitor: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var item: NSStatusItem!
    private let panel = StatusPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                    backing: .buffered, defer: false)
    private var outside: Any?
    private var local: Any?
    private var preferredSize = NSSize.zero
    private let data = Readings()
    private let rankings = Rankings()
    private var timer: Timer?
    private var last = ""
    private let service = SMAppService.mainApp

    func applicationDidFinishLaunching(_ note: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        item.button?.imagePosition = .imageOnly
        if CommandLine.arguments.contains("--enable-login"), service.status == .notRegistered || service.status == .notFound {
            do { try service.register() } catch { print("Registration error: \(error)") }
        }
        data.login = service.status
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.title = "SSD Monitor"
        let content = NSHostingView(rootView: Panel(data: data, rankings: rankings,
            dismiss: { [weak self] in self?.hidePanel() },
            toggleLogin: { [weak self] in self?.toggleLogin() },
            openActivity: { [weak self] in
                self?.hidePanel()
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
                    NSWorkspace.shared.open(url)
                }
            }))
        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 16
        background.layer?.masksToBounds = true
        background.layer?.borderWidth = 0.5
        background.layer?.borderColor = NSColor.separatorColor.cgColor
        preferredSize = content.fittingSize
        content.sizingOptions = []
        content.frame = NSRect(origin: .zero, size: preferredSize)
        background.frame = content.frame
        content.autoresizingMask = [.width, .height]
        background.addSubview(content)
        panel.contentView = background
        NotificationCenter.default.addObserver(self, selector: #selector(hidePanel),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(hidePanel),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        render()
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.data.sample()
            self?.render()
        }
        t.tolerance = 0.25
        RunLoop.main.add(t, forMode: .common)
        timer = t
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.didWakeNotification, object: nil)
        if CommandLine.arguments.contains("--verify") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
                print(data.description, "visible", item.isVisible, "login", service.status == .enabled,
                      "pressure", data.pressure, "swap", data.swapUsed, "GPU", data.gpu ?? -1,
                      "bar width", item.button?.image?.size.width ?? 0)
                if CommandLine.arguments.contains("--check-panel") {
                    togglePanel()
                    print("Panel", panel.frame, "fits", item.button?.window?.screen?.visibleFrame.contains(panel.frame) == true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
                        print("Live rows", rankings.cpu.count, rankings.ram.count, "polls", rankings.polls)
                        hidePanel()
                        let stopped = rankings.polls
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [self] in
                            print("Dismissed", !panel.isVisible, "polls after closing", rankings.polls - stopped)
                            fflush(stdout)
                        }
                    }
                }
                fflush(stdout)
            }
        }
    }

    @objc private func togglePanel() {
        if panel.isVisible { hidePanel(); return }
        guard let button = item.button, let window = button.window, let screen = window.screen else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        data.login = service.status
        panel.setFrame(panelFrame(anchor: anchor, visible: screen.visibleFrame, size: preferredSize), display: true)
        panel.makeKeyAndOrderFront(nil)
        rankings.start()
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        outside = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in self?.hidePanel() }
        local = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown)) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyDown {
                if event.keyCode == 53 { self.hidePanel(); return nil }
            } else if event.window !== self.panel && event.window !== self.item.button?.window {
                self.hidePanel()
            }
            return event
        }
    }
    @objc private func hidePanel() {
        rankings.stop()
        if let outside { NSEvent.removeMonitor(outside); self.outside = nil }
        if let local { NSEvent.removeMonitor(local); self.local = nil }
        panel.orderOut(nil)
    }
    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.panel.isVisible, !self.panel.isKeyWindow else { return }
            self.hidePanel()
        }
    }
    private func toggleLogin() {
        do {
            if service.status == .enabled { try service.unregister() }
            else { try service.register() }
        } catch { NSAlert(error: error).runModal() }
        data.login = service.status
    }
    @objc private func woke() { data.sample(reset: true); render() }
    private func render() {
        guard last != data.description else { return }
        last = data.description
        item.button?.image = strip([data.free, data.load, data.usage])
        item.button?.toolTip = last + "\nSSD excludes purgeable space"
        item.button?.setAccessibilityLabel(last)
    }
}

if CommandLine.arguments.contains("--test") {
    for (number, text) in [(110.0,"110"), (10,"10"), (10.9,"11"), (1.5,"1.5"), (9.99,"10"),
                           (1,"1"), (0,"0"), (0.01,"<0.1"), (9.4,"9.4")] {
        if compact(number) != text { print(number,compact(number),text); exit(1) }
    }
    precondition(Disk.gb(53_270_000_000) == "53GB")
    precondition(Disk(free: 10, total: 100).percent == 10)
    let a = Ticks(user: .max, system: 0, idle: 10, nice: 0)
    precondition(Ticks(user: 0, system: 1, idle: 16, nice: 0).busy(since: a) == 25)
    precondition(a.busy(since: a) == nil)
    for origin in [-1440, 0, 1920] {
        let visible = NSRect(x: origin, y: 45, width: 1440, height: 810)
        for x in [0, 680, 1390] {
            let anchor = NSRect(x: origin + x, y: 858, width: 146, height: 24)
            let rect = panelFrame(anchor: anchor, visible: visible, size: NSSize(width: 316, height: 460))
            precondition(visible.contains(rect) && rect.maxY <= anchor.minY - 5)
        }
    }
    let old = Snapshot(time: 10, tasks: [
        3: TaskUsage(parent: 1, start: 1, ticks: 10, bytes: 20),
        4: TaskUsage(parent: 3, start: 2, ticks: 30, bytes: 30),
        5: TaskUsage(parent: 4, start: 3, ticks: 0, bytes: 30)])
    let new = Snapshot(time: 110, tasks: [
        3: TaskUsage(parent: 1, start: 1, ticks: 60, bytes: 40),
        4: TaskUsage(parent: 3, start: 2, ticks: 80, bytes: 60),
        5: TaskUsage(parent: 4, start: 4, ticks: 90, bytes: 15),
        6: TaskUsage(parent: 1, start: 6, ticks: 90, bytes: 200)])
    let grouped = new.totals(since: old, owners: [3: "Browser"], cores: 4)
    precondition(grouped.count == 1 && grouped["Browser"]?.bytes == 115 && grouped["Browser"]?.cpu == 25)
    print("GPU", gpuLoad() ?? -1)
    let sample = Readings()
    for _ in 0..<12 where sample.samples.isEmpty { usleep(250000); sample.sample() }
    print("sample",sample.description); fflush(stdout)
    precondition(sample.disk != nil && sample.memory != nil && !sample.samples.isEmpty)
    precondition((0...100).contains(sample.samples.last!))
    print(sample.description, "pressure", sample.pressure, "swap", sample.swapUsed)
    exit(0)
}
let app = NSApplication.shared
let monitor = Monitor()
app.delegate = monitor
app.run()
