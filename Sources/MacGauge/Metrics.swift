import Foundation

func mgHeat(_ temperature: Double) -> Int32 {
    guard temperature > 0, temperature < 130 else { return 0 }
    return temperature >= 85 ? 4 : temperature >= 70 ? 2 : 1
}

func mgPressure(_ level: Int32) -> Int32 {
    [1, 2, 4].contains(level) ? level : 0
}

func mgSensor(_ label: String) -> Int32 {
    var found: Int32 = 0
    for word in label.lowercased().split(whereSeparator: { !$0.isASCII || !$0.isLetter }) {
        let kind: Int32
        switch word {
        case "battery", "ssd", "vram", "nand": return 0
        case "cpu", "pcore", "ecore": kind = 1
        case "gpu": kind = 2
        case "dram", "ram", "lpddr", "dimm": kind = 3
        default: continue
        }
        if found != 0 && found != kind { return 0 }
        found = kind
    }
    return found
}

func mgSecondPress(_ elapsed: Double, _ presses: UInt32, _ inside: Bool, _ modified: Bool) -> Bool {
    presses == 1 && inside && !modified && (0...0.30).contains(elapsed)
}

func mgMenuSpeed(_ mbps: Double) -> (value: Double, unit: Int) {
    guard mbps >= 0, mbps.isFinite else { return (0, 0) }
    var value = mbps
    for unit in 1...3 {
        if value < 999.995 { return (value, unit) }
        value /= 1000
    }
    return (0, 0)
}

func mgRateMbps(_ bytes: UInt64, _ seconds: Double) -> Double {
    seconds > 0 && seconds.isFinite ? Double(bytes) * 8 / seconds / 1_000_000 : -1
}

func mgWatts(_ mw: Double) -> Double {
    (50...500_000).contains(mw) ? mw / 1000 : -1
}

func mgDrop(_ start: Int, _ distance: Double) -> Int {
    guard distance.isFinite else { return start }
    return Int(min(2, max(0, Double(start) + (distance / 32).rounded())))
}

func mgRank(_ index: Int, _ start: Int, _ end: Int) -> Int {
    if index == start { return end }
    if start < index && index <= end { return index - 1 }
    if end <= index && index < start { return index + 1 }
    return index
}

struct MenuLayout {
    let networkX: Double
    let width: Double

    init(spans: [CGFloat], networkWidth: CGFloat?) {
        let hardware = spans.reduce(0, +) + 3 * CGFloat(max(0, spans.count - 1))
        networkX = hardware + (spans.isEmpty || networkWidth == nil ? 0 : 3)
        width = networkX + (networkWidth ?? 0)
    }
}
