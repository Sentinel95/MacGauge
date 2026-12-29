import Darwin
import Combine
import AppKit
import ServiceManagement
import SwiftUI
import SystemConfiguration
import IOKit

struct Rates: Sendable {
    let down, up: Double?
    static let waiting = Rates(down:nil, up:nil)
    func reading(_ value: Double?, _ kbps: Bool) -> String {
        let (number, unit) = MenuBadge.speed(value, kbps)
        return number + " " + unit
    }
    func dashboard(_ kbps: Bool) -> String {
        "↑ " + reading(up,kbps) + "  ↓ " + reading(down,kbps)
    }
}

struct Counts {
    let received, sent: UInt64
    func rates(from old: Counts, seconds: Double) -> Rates? {
        guard seconds > 0, seconds < 15, received >= old.received, sent >= old.sent else { return nil }
        return Rates(down: mgRateMbps(received-old.received, seconds),
                     up: mgRateMbps(sent-old.sent, seconds))
    }
}

struct Snapshot: Sendable {
    var watts = "—"
    var cpu = "—"
    var gpu = "—"
    var ram = "—"
    var memoryRows = [(String,String)]()
    var pressure = 0
    var network = [String:Rates]()
    var names = [String:String]()
    var system = [(String,String)]()
    var degrees = [String:Double]()
    var temperaturesList = [(String,String)]()
}
actor Sampler {
    static let shared = Sampler()
    private init() {}
    var previous = [String:Counts]()
    var time = 0.0
    var generation = -1
    private var cpu = CPUCounter()
    private var thermal: TemperatureProbe?
    private var retryThermalAt = 0.0
    private var interfaceNames = [String:String]()
    private var refreshNamesAt = 0.0
    // Driver counters are optional. Preserve real idle readings of zero.
    private func gpuUsage() -> String {
        for driver in ["AGXAccelerator", "IOAccelerator"] {
            var iterator: io_iterator_t = 0
            guard let matching = driver.withCString({ IOServiceMatching($0) }),
                  IOServiceGetMatchingServices(0, matching, &iterator) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(iterator) }
            while true {
                let service = IOIteratorNext(iterator)
                if service == 0 { break }
                defer { IOObjectRelease(service) }
                guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString,
                          kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any],
                      let number = stats["Device Utilization %"] as? NSNumber else { continue }
                let value = number.doubleValue
                if value.isFinite && value >= 0 && value <= 100 {
                    return String(format: "%.0f%%", value)
                }
            }
        }
        return "—"
    }

    func sample(_ id:Int) -> Snapshot {
        var result = Snapshot()
        let fresh = id != generation
        generation = id
        let load = cpu.sample()
        if !fresh && load >= 0 { result.cpu = String(format:"%.0f%%",load) }
        let now = ProcessInfo.processInfo.systemUptime
        let counters = networkCounters()
        let changed = counters.keys != previous.keys
        for (key,count) in counters {
            result.network[key] = fresh ? .waiting : (previous[key].flatMap { count.rates(from:$0,seconds:now-time) } ?? .waiting)
        }
        previous = counters
        time = now
        if (fresh || changed || now >= refreshNamesAt), let interfaces = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] {
            interfaceNames.removeAll()
            refreshNamesAt = now + 60
            for item in interfaces {
                if let key = SCNetworkInterfaceGetBSDName(item), let name = SCNetworkInterfaceGetLocalizedDisplayName(item) {
                    interfaceNames[key as String] = name as String
                }
            }
        }
        result.names = interfaceNames
        let info = ProcessInfo.processInfo
        result.gpu = gpuUsage()
        let m = readMemory()
        let physical = Double(info.physicalMemory)
        func amount(_ bytes:Double) -> String {
            guard bytes >= 0 else { return "Unavailable" }
            if bytes == 0 { return "0 MB" }
            return bytes < 1073741824 ? String(format:"%.1f MB",bytes/1048576)
                                     : String(format:"%.2f GB",bytes/1073741824)
        }
        result.pressure = Int(mgPressure(m.pressure))
        result.memoryRows = [("Physical Memory",amount(physical))]
        if m.valid && physical > 0 && m.used <= physical {
            result.ram = String(format:"%.0f%%",100*m.used/physical)
            result.memoryRows += [
                ("Memory Used · estimated",amount(m.used) + "  (" + result.ram + ")"),
                ("App Memory · estimated",amount(m.app)),
                ("Wired Memory",amount(m.wired)),
                ("Compressed",amount(m.compressed)),
                ("Cached Files · estimated",amount(m.cached))]
        } else { result.memoryRows.append(("Memory Used","Unavailable")) }
        result.memoryRows.append(("Swap Used",amount(m.swap)))
        let disk = try? FileManager.default.attributesOfFileSystem(forPath:NSHomeDirectory())
        if let free = disk?[.systemFreeSize] as? NSNumber, let total = disk?[.systemSize] as? NSNumber {
            result.system.append(("Home volume · free",String(format:"%.1f / %.1f GB",free.doubleValue/1e9,total.doubleValue/1e9)))
        } else { result.system.append(("Home volume","Unavailable")) }
        let state:String
        switch info.thermalState {
        case .nominal: state="Normal"
        case .fair: state="Fair"
        case .serious: state="Serious"
        case .critical: state="Critical"
        @unknown default: state="Unknown"
        }
        result.system.append(("Thermal status",state))
        let service = IOServiceGetMatchingService(0,IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            func number(_ key:String) -> Double? {
                (IORegistryEntryCreateCFProperty(service,key as CFString,kCFAllocatorDefault,0)?.takeRetainedValue() as? NSNumber)?.doubleValue
            }
            if let telemetry = IORegistryEntryCreateCFProperty(service, "PowerTelemetryData" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSDictionary,
               let load = telemetry["SystemLoad"] as? NSNumber, CFGetTypeID(load) != CFBooleanGetTypeID() {
                let watts = mgWatts(load.doubleValue)
                if watts > 0 { result.watts = String(format:"%.1f W", watts) }
            }
            if let current=number("CurrentCapacity"), let maxCharge=number("MaxCapacity"), maxCharge>0 {
                result.system.append(("Battery",String(format:"%.0f%%",100*current/maxCharge)))
            }
            if let cycles=number("CycleCount") { result.system.append(("Battery cycles",String(Int(cycles)))) }
            if let mv=number("Voltage") { result.system.append(("Battery voltage",String(format:"%.2f V",mv/1000))) }
        } else { result.system.append(("Battery","Unavailable")) }
        result.system.append(("System power", result.watts == "—" ? "Unavailable" : result.watts))
        // Retry transient IOKit failures without creating a client on every tick.
        if thermal == nil && (fresh || now >= retryThermalAt) {
            thermal = TemperatureProbe()
            retryThermalAt = now + 60
        }
        let sensors = thermal?.readings() ?? []
        if sensors.isEmpty && now >= retryThermalAt { thermal = nil }
        result.degrees = Dictionary(sensors, uniquingKeysWith: { max($0,$1) })
        result.temperaturesList = sensors.sorted { $0.0 < $1.0 }.map { ($0.0,String(format:"%.1f °C",$0.1)) }
        return result
    }
}

@MainActor final class Monitor: ObservableObject {
    @Published var pressureHistory = [Int]()
    @Published var data = Snapshot()
    @Published var running = UserDefaults.standard.object(forKey:"running") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(running,forKey:"running")
            restart()
        }
    }
    @Published var order = MetricOrder.load() {
        didSet { UserDefaults.standard.set(order,forKey:"metricOrder") }
    }
    var displayOrder: [String] { MetricOrder.display(order, power: powerVisible) }
    @Published var powerVisible = UserDefaults.standard.object(forKey:"powerVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(powerVisible, forKey:"powerVisible") }
    }
    @Published var cpuVisible = true
    @Published var gpuVisible = UserDefaults.standard.object(forKey:"gpuVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(gpuVisible, forKey:"gpuVisible") }
    }
    @Published var ramVisible = UserDefaults.standard.object(forKey:"ramVisible") as? Bool ?? true {
        didSet { UserDefaults.standard.set(ramVisible, forKey:"ramVisible") }
    }
    @Published var kbps = UserDefaults.standard.bool(forKey:"networkKbps") {
        didSet { UserDefaults.standard.set(kbps,forKey:"networkKbps") }
    }
    @Published var netVisible = true
    @Published var selected = ""
    private var timer:Timer?
    private var generation = 0
    private var busy = false
    init() { restart() }
    func restart() {
        timer?.invalidate()
        timer = nil
        generation += 1
        pressureHistory.removeAll()
        data = Snapshot()
        guard running else { return }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval:2,repeats:true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer?.tolerance = 0.3
    }
    func tick() {
        guard running, !busy else { return }
        busy = true
        let id = generation
        Task(priority: .utility) { @MainActor in
            let value = await Sampler.shared.sample(id)
            self.busy = false
            guard self.running, self.generation == id else { return }
            self.pressureHistory = Array((self.pressureHistory + [value.pressure]).suffix(60))
            self.data = value
            if value.network[self.selected] == nil { self.selected = value.network.keys.sorted().first ?? "" }
        }
    }
    @Published var sources = UserDefaults.standard.dictionary(forKey:"heatSources") as? [String:String] ?? [:] {
        didSet { UserDefaults.standard.set(sources,forKey:"heatSources") }
    }
    func temperature(_ name:String) -> Double? {
        if let key = sources[name], !key.isEmpty { return data.degrees[key] }
        let kind: Int32 = name == "CPU" ? 1 : 2
        return data.degrees.compactMap { entry -> Double? in
            let sensorKind = mgSensor(entry.key)
            return sensorKind == kind ? entry.value : nil
        }.max()
    }
    func heatText(_ name:String) -> String {
        guard let t = temperature(name) else { return "Unavailable" }
        return String(format:"%.1f °C",t)
    }
    var summary:String {
        guard running else { return "Paused" }
        let items = displayOrder.compactMap { key -> String? in
            switch key {
            case "CPU" where cpuVisible: return "CPU " + data.cpu
            case "GPU" where gpuVisible: return "GPU " + data.gpu
            case "RAM" where ramVisible: return "RAM " + data.ram
            case "Power" where powerVisible: return "System power " + data.watts
            default: return nil
            }
        }
        return items.joined(separator:"  ")
    }
    func name(_ key:String) -> String { (data.names[key] ?? "Network") + " · " + key }
}

struct Controls: View {
    @ObservedObject var monitor: Monitor
    var body: some View {
        Toggle("Monitoring",isOn:$monitor.running)
        Toggle("Show CPU in menu bar",isOn:$monitor.cpuVisible)
        Toggle("Show GPU in menu bar",isOn:$monitor.gpuVisible)
        Toggle("Show RAM in menu bar",isOn:$monitor.ramVisible)
        Toggle("Show system watts in menu bar",isOn:$monitor.powerVisible)
        Toggle("Show network in menu bar",isOn:$monitor.netVisible)
        Toggle("Use kbps for network speeds",isOn:$monitor.kbps)
        if !monitor.data.network.isEmpty {
            Picker("Menu bar connection",selection:$monitor.selected) {
                ForEach(monitor.data.network.keys.sorted(),id: \.self) { key in
                    Text(monitor.name(key)).tag(key)
                }
            }
        }
    }
}
struct Dashboard: View {
    @ObservedObject var monitor: Monitor
    func rows(_ list:[(String,String)]) -> some View {
        ForEach(list.indices,id: \.self) { index in
            LabeledContent(list[index].0,value:list[index].1).monospacedDigit()
        }
    }
    var body: some View {
        Form {
            Section("Menu bar order · Drag or use the arrows") {
                if monitor.powerVisible {
                    Label("System watts · Pinned left",systemImage:"pin.fill").foregroundStyle(.secondary)
                }
                OrderRows(order:$monitor.order)
            }
            Section("Menu bar") { Controls(monitor:monitor) }
            if monitor.running {
                Section("Memory") {
                    PressureView(levels: monitor.pressureHistory)
                    rows(monitor.data.memoryRows)
                    Text("Memory used combines estimated app memory, wired memory and compressed RAM. Cached files can be reclaimed.").font(.caption).foregroundStyle(.secondary)
                }
                Section("System") {
                    LabeledContent("CPU usage",value:monitor.data.cpu)
                    rows(monitor.data.system)
                }
                Section("Network · ↑ Upload   ↓ Download") {
                    if monitor.data.network.isEmpty { Text("No active Ethernet or Wi-Fi interface detected").foregroundStyle(.secondary) }
                    ForEach(monitor.data.network.keys.sorted(),id: \.self) { key in
                        LabeledContent(monitor.name(key),value:monitor.data.network[key]?.dashboard(monitor.kbps) ?? "—").monospacedDigit()
                    }
                    Text("Includes local traffic. Rates appear after two samples.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Menu bar underlines") {
                    Text("CPU stays white. GPU shows temperature and RAM shows memory pressure.")
                    ForEach(["CPU","GPU"],id: \.self) { name in
                        Picker(name + " · " + monitor.heatText(name), selection: Binding(
                            get: { monitor.sources[name] ?? "" },
                            set: { monitor.sources[name] = $0 }
                        )) {
                            Text("Automatic").tag("")
                            ForEach(monitor.data.degrees.keys.sorted(),id: \.self) { key in
                                Text(key).tag(key)
                            }
                            if let selected = monitor.sources[name], !selected.isEmpty, monitor.data.degrees[selected] == nil {
                                Text(selected + " (unavailable)").tag(selected)
                            }
                        }
                    }
                    Text("Temperature guide only · Green below 70 °C · Yellow from 70 °C · Red from 85 °C · Gray when unavailable. Automatic uses the highest matching sensor.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Temperature sensors") {
                    if monitor.data.temperaturesList.isEmpty { Text("No temperature readings available").foregroundStyle(.secondary) }
                    rows(monitor.data.temperaturesList)
                }
            } else {
                Text("Monitoring paused. Resume here or from the menu bar.")
            }
        }.formStyle(.grouped).frame(minWidth:480,idealWidth:550,minHeight:360,idealHeight:620)
    }
}
@MainActor private final class DashboardWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift, .function])
        if event.type == .keyDown, modifiers == .command,
           event.charactersIgnoringModifiers?.lowercased() == "q" {
            NSApp.terminate(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
    let monitor = Monitor()
    private var status: StatusControl?
    private var dashboard: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = StatusControl(monitor: monitor) { [weak self] in self?.showDashboard() }
        if CommandLine.arguments.contains("--test-drag") { showDashboard() }
        if CommandLine.arguments.contains("--self-test-startup") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
                checkStartup(retries: 5)
            }
        }
    }

    private func checkStartup(retries: Int) {
        let policy = NSApp.activationPolicy()
        var failures = [String]()
        if policy != .accessory { failures.append("Expected accessory activation policy, got \(policy.rawValue)") }
        if dashboard != nil { failures.append("Dashboard was created during startup") }
        if status?.hasButton != true { failures.append("Missing menu bar button") }
        for window in NSApp.windows where window.isVisible && !(window is NSPanel) && window.styleMask.contains(.titled) {
            failures.append("Unexpected visible window: \(type(of: window)) title=\(window.title)")
        }
        if !failures.isEmpty && retries > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [self] in
                checkStartup(retries: retries - 1)
            }
            return
        }
        for reason in failures { print("FAIL: menu-only startup: " + reason) }
        if !failures.isEmpty { exit(1) }
        print("PASS: accessory mode, menu bar button present, dashboard closed")
        exit(0)
    }

    func applicationShouldSaveApplicationState(_ sender: NSApplication) -> Bool { false }
    func applicationShouldRestoreApplicationState(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Only the menu item and double-click shortcut request the dashboard.
        return false
    }

    func showDashboard() {
        // Wait until the status menu has dismissed before requesting focus.
        DispatchQueue.main.async { [self] in
            let window: NSWindow
            if let existing = dashboard {
                window = existing
            } else {
                window = DashboardWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 600),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable],
                                  backing: .buffered, defer: false)
                window.title = "MacGauge"
                window.isReleasedWhenClosed = false
                window.isRestorable = false
                window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
                window.contentViewController = NSHostingController(rootView: Dashboard(monitor: monitor))
                window.setContentSize(NSSize(width: 560, height: 600))
                window.center()
                dashboard = window
            }
            NSApp.unhide(nil)
            if window.isMiniaturized { window.deminiaturize(nil) }
            if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(window.frame) }) {
                window.center()
            }
            if #available(macOS 14.0, *) { NSApp.activate() }
            else { NSApp.activate(ignoringOtherApps: true) }
            window.makeKeyAndOrderFront(nil)
            if !window.isKeyWindow { window.orderFrontRegardless() }
            DispatchQueue.main.asyncAfter(deadline:.now() + 0.15) { [weak window] in
                guard let window else { return }
                if window.isVisible && !window.isMiniaturized && NSApp.isActive && !window.isKeyWindow {
                    window.makeKeyAndOrderFront(nil)
                }
                NSLog("MacGauge 0.1.33 dashboard visible=%d key=%d", window.isVisible ? 1 : 0, window.isKeyWindow ? 1 : 0)
            }
        }
    }
}

// Use AppKit for launch. SwiftUI is hosted only when the user requests the dashboard.
@main @MainActor enum GaugeApp {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--self-test-menu") {
            exit((MetricOrder.test() && MenuBadge.runSelfTests()) ? 0 : 1)
        }
        let delegate = Delegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

struct PressureView: View {
    let levels: [Int]
    private func color(_ n:Int) -> Color {
        switch n { case 1: return .green; case 2: return .yellow; case 4: return .red; default: return .gray }
    }
    var body: some View {
        let level = levels.last ?? 0
        let label = [1:"Normal",2:"Warning",4:"Critical"][level] ?? "Unavailable"
        VStack(alignment:.leading,spacing:6) {
            LabeledContent("Memory Pressure") {
                Circle().fill(color(level)).frame(width:8,height:8)
                Text(label)
            }
            Canvas { context, size in
                let step = size.width / 60
                for (i,n) in levels.enumerated() {
                    let height = size.height * ([1:CGFloat(0.28),2:0.62,4:1][n] ?? 0.06)
                    let rect = CGRect(x:CGFloat(60-levels.count+i)*step,y:size.height-height,
                                      width:max(1,step-1),height:height)
                    context.fill(Path(rect),with:.color(color(n)))
                }
            }.frame(height:40).background(Color.secondary.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius:4))
            Text("Last 60 samples · newest at right · gray means unavailable").font(.caption).foregroundStyle(.secondary)
        }
    }
}

@MainActor final class StatusControl: NSObject {
    let monitor: Monitor
    let show: () -> Void
    private let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    var hasButton: Bool { item.button != nil }
    private var subscription: AnyCancellable?
    private var hitView: StatusHitView?
    private var pressed = false
    private var menuOpen = false

    // Only a visibility/paused change can alter the status item length.
    private func setLength(_ length: CGFloat) {
        if item.length != length { item.length = length }
    }
    init(monitor: Monitor, show: @escaping () -> Void) {
        self.monitor = monitor
        self.show = show
        super.init()
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on:[.leftMouseUp,.rightMouseUp])
            // Intercept pointer events in a clear child view instead of entering
            // the NSButton tracking loop (which highlights on mouse-down).
            let hit = StatusHitView(frame: button.bounds)
            hit.autoresizingMask = [.width, .height]
            hit.setAccessibilityElement(false)
            hit.onPress = { [weak self] down in
                guard let self else { return }
                self.pressed = down
                if !down { self.item.button?.highlight(false) }
            }
            hit.onRelease = { [weak self] event, alternate in
                self?.released(at: event.timestamp, alternate: alternate, option: event.modifierFlags.contains(.option))
            }
            hit.onCancel = { [weak self] in self?.item.button?.highlight(false) }
            button.addSubview(hit, positioned: .above, relativeTo: nil)
            hitView = hit
        }
        subscription = monitor.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }
        refresh()
    }
    private func refresh() {
        guard !pressed, !menuOpen, let button = item.button else { return }
        let summary = monitor.summary
        var description = summary
        if monitor.running && (!summary.isEmpty || monitor.netVisible) {
            let rate: Rates? = monitor.netVisible ? (monitor.data.network[monitor.selected] ?? Rates.waiting) : nil
            var fields = [MenuMetric]()
            func add(_ name:String, _ usage:String) {
                fields.append(MenuMetric(name: name, value: usage, level: mgHeat(monitor.temperature(name) ?? -1)))
                description += " · " + name + " temperature " + monitor.heatText(name)
            }
            if monitor.cpuVisible { add("CPU",monitor.data.cpu) }
            if monitor.gpuVisible { add("GPU",monitor.data.gpu) }
            if monitor.ramVisible {
                fields.append(MenuMetric(name: "RAM", value: monitor.data.ram, level: Int32(monitor.data.pressure)))
                let status = [1:"normal",2:"warning",4:"critical"][monitor.data.pressure] ?? "unavailable"
                description += " · Memory pressure " + status
            }
            if monitor.powerVisible { fields.append(MenuMetric(name:"Power",value:monitor.data.watts,level:0)) }
            if let rate { description += " · Upload " + rate.reading(rate.up,monitor.kbps) + ", download " + rate.reading(rate.down,monitor.kbps) }
            let ordered = monitor.displayOrder.compactMap { key in fields.first { $0.name == key } }
            let badge = MenuBadge(fields: ordered, rate: rate, kbps: monitor.kbps)
            setLength(ceil(badge.size.width))
            button.imageScaling = .scaleNone
            button.title = ""
            button.imagePosition = .imageOnly
            button.image = badge.makeImage(appearance: button.effectiveAppearance, backingScale: button.window?.backingScaleFactor ?? 2)
        } else {
            if summary.isEmpty {
                setLength(28)
                button.imagePosition = .imageOnly
                button.title = ""
                button.image = NSImage(systemSymbolName:"waveform.path.ecg",accessibilityDescription:"MacGauge")
            } else {
                setLength(64)
                button.imagePosition = .noImage
                button.image = nil
                button.title = summary
            }
        }
        button.setAccessibilityLabel("MacGauge " + description)
        let tip = description + "\nClick for menu · Double-click or Option-click for dashboard"
        button.toolTip = tip
        hitView?.toolTip = tip
    }

    // Accessibility/keyboard fallback if AppKit invokes the status button itself.
    @objc private func clicked(_ sender:NSStatusBarButton) {
        sender.highlight(false)
        let event = NSApp.currentEvent
        let mouse = event?.type == .leftMouseUp || event?.type == .rightMouseUp
        let alternate = !mouse || event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        released(at: event?.timestamp ?? ProcessInfo.processInfo.systemUptime, alternate: alternate, option: event?.modifierFlags.contains(.option) == true)
    }

    private func released(at time: TimeInterval, alternate: Bool, option: Bool) {
        guard !menuOpen else { return }
        item.button?.highlight(false)
        if !alternate && option { show(); return }
        menu(firstRelease: alternate ? nil : time)
    }

    private func menu(firstRelease: TimeInterval?) {
        guard !menuOpen, let button = item.button else { return }
        // AppKit can consume the second press while tracking the popup.
        // Compare two snapshots instead of installing a monitor or polling.
        let before = firstRelease.map { _ in
            CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown)
        }
        menuOpen = true
        // NSMenu handles its own tracking. Never leave a pressed status button
        // behind when the menu closes or an action opens the dashboard.
        defer {
            menuOpen = false
            button.highlight(false)
            refresh()
        }
        let list = NSMenu()
        func add(_ title:String,_ tag:Int,_ checked:Bool? = nil) -> NSMenuItem {
            let entry = NSMenuItem(title:title,action:#selector(choose(_:)),keyEquivalent:"")
            entry.target = self
            entry.tag = tag
            if let checked { entry.state = checked ? .on : .off }
            list.addItem(entry)
            return entry
        }
        _ = add("Show Dashboard",0)
        if monitor.running {
            let ram = NSMenuItem(title:"Memory · " + monitor.data.ram,action:nil,keyEquivalent:"")
            let details = NSMenu()
            for (key,value) in monitor.data.memoryRows {
                details.addItem(withTitle:key + "    " + value,action:nil,keyEquivalent:"")
            }
            ram.submenu = details
            list.addItem(ram)
        }
        list.addItem(.separator())
        let login = SMAppService.mainApp.status
        _ = add(login == .requiresApproval ? "Open at Login (approval needed)…" : "Open at Login", 9, login == .enabled)
        _ = add("Monitoring",1,monitor.running)
        _ = add("Show CPU in menu bar",2,monitor.cpuVisible)
        _ = add("Show GPU in menu bar",3,monitor.gpuVisible)
        _ = add("Show RAM in menu bar",4,monitor.ramVisible)
        _ = add("Show system watts in menu bar",10,monitor.powerVisible)
        _ = add("Show network in menu bar",5,monitor.netVisible)
        _ = add("Use kbps for network speeds",8,monitor.kbps)
        if !monitor.data.network.isEmpty {
            list.addItem(.separator())
            for key in monitor.data.network.keys.sorted() {
                add(monitor.name(key),6,key == monitor.selected).representedObject = key
            }
        }
        list.addItem(.separator())
        list.addItem(withTitle:"MacGauge 0.1.33",action:nil,keyEquivalent:"")
        add("Quit MacGauge",7).keyEquivalent = "q"
        let selected = list.popUp(positioning:nil,at:NSPoint(x:0,y:button.isFlipped ? button.bounds.maxY : 0),in:button)
        guard !selected, let before, let firstRelease, let window = button.window else { return }
        let after = CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown)
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        let modified = !NSEvent.modifierFlags.intersection([.control, .option]).isEmpty
        let elapsed = ProcessInfo.processInfo.systemUptime - firstRelease
        if mgSecondPress(elapsed, after &- before, rect.contains(NSEvent.mouseLocation), modified) {
            show()
        }
    }
    private func toggleLogin() {
        let service = SMAppService.mainApp
        func notice(_ message: String, settings: Bool = false) {
            let alert = NSAlert()
            alert.messageText = "MacGauge — Open at Login"
            alert.informativeText = message
            if settings { alert.addButton(withTitle: "Open Login Items") }
            alert.addButton(withTitle: settings ? "Cancel" : "OK")
            if alert.runModal() == .alertFirstButtonReturn && settings {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
                return
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
                return
            default:
                let location = try Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey])
                if location.volumeIsReadOnly == true {
                    notice("Quit MacGauge, copy it to Applications and open that copy before enabling Open at Login.")
                    return
                }
                try service.register()
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    notice("Check MacGauge in System Settings to confirm login access.", settings: true)
                }
            }
        } catch {
            notice("Could not change Open at Login. " + error.localizedDescription, settings: true)
        }
    }

    @objc private func choose(_ entry:NSMenuItem) {
        switch entry.tag {
        case 0: show()
        case 1: monitor.running.toggle()
        case 2: monitor.cpuVisible.toggle()
        case 3: monitor.gpuVisible.toggle()
        case 4: monitor.ramVisible.toggle()
        case 5: monitor.netVisible.toggle()
        case 6: if let key = entry.representedObject as? String { monitor.selected = key }
        case 10: monitor.powerVisible.toggle()
        case 8: monitor.kbps.toggle()
        case 9: DispatchQueue.main.async { [weak self] in self?.toggleLogin() }
        case 7: NSApp.terminate(nil)
        default: break
        }
    }

}

// The overlay captures complete clicks without drawing any press highlight.
// No custom event monitor, permission, or continuous polling is needed.
@MainActor final class StatusHitView: NSView {
    var onPress: ((Bool) -> Void)?
    var onRelease: ((NSEvent, Bool) -> Void)?
    var onCancel: (() -> Void)?
    private var leftStarted = false
    private var rightStarted = false
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        leftStarted = true
        onPress?(true)
    }
    override func mouseUp(with event: NSEvent) {
        let valid = leftStarted && bounds.contains(convert(event.locationInWindow, from: nil))
        leftStarted = false
        onPress?(rightStarted)
        if valid { onRelease?(event, event.modifierFlags.contains(.control)) }
        else { onCancel?() }
    }
    override func rightMouseDown(with event: NSEvent) {
        rightStarted = true
        onPress?(true)
    }
    override func rightMouseUp(with event: NSEvent) {
        let valid = rightStarted && bounds.contains(convert(event.locationInWindow, from: nil))
        rightStarted = false
        onPress?(leftStarted)
        if valid { onRelease?(event, true) }
        else { onCancel?() }
    }
    override func mouseDragged(with event: NSEvent) {}
    override func rightMouseDragged(with event: NSEvent) {}
}
