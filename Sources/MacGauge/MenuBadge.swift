import AppKit

struct MenuMetric {
    let name: String
    let value: String
    let level: Int32
}

@MainActor struct MenuBadge {
    let fields: [MenuMetric]
    let rate: Rates?
    var kbps: Bool = false
    private let compact = NSFont.monospacedDigitSystemFont(ofSize:10, weight:.medium)
    private let large = NSFont.menuBarFont(ofSize:0)
    private let small = NSFont.monospacedDigitSystemFont(ofSize:9, weight:.medium)

    private static let tracking: CGFloat = -0.3
    private static let netGap: CGFloat = 1
    private func width(_ text: String, _ font: NSFont) -> CGFloat {
        if font == large {
            return ceil(NSAttributedString(string:text,attributes:[.font:font]).size().width)
        }
        return ceil((text as NSString).size(withAttributes:[.font:font, .kern:font.pointSize == 10 ? Self.tracking : 0]).width)
    }
    private var spans: [CGFloat] {
        fields.map { field in
            // Keep the whole status item stable when the network is visible.
            if rate != nil {
                if field.name == "Power" { return width("888.8 W",large) }
                return width(field.name,compact) + 1 + width("100%",compact)
            }
            if field.name == "Power" { return width(field.value == "—" ? "— W" : field.value, large) }
            return width(field.name, compact) + 1 + width(field.value, compact)
        }
    }
    private var arrowWidth: CGFloat { max(width("↓", small), width("↑", small)) }
    
    private var numberWidth: CGFloat { width(kbps ? "88888888" : "888888", small) }
    private var unitWidth: CGFloat {
        (kbps ? ["kbps"] : ["Mbps", "Gbps", "Tbps"]).map { width($0, small) }.max() ?? 0
    }
    var layout: MenuLayout {
        let networkWidth = arrowWidth + numberWidth + unitWidth + 2 * Self.netGap
        return MenuLayout(spans: spans, networkWidth: rate == nil ? nil : networkWidth)
    }
    var size: NSSize { NSSize(width: CGFloat(layout.width) + 2, height: 20) }

    nonisolated static func speed(_ raw: Double?, _ kbps: Bool = false) -> (String, String) {
        if kbps {
            guard let raw, raw.isFinite, raw >= 0 else { return ("—","kbps") }
            let k = raw * 1000
            if k >= 99999999.5 { return (">99M","kbps") }
            return (String(format:k < 999.995 ? "%.2f" : "%.0f", k),"kbps")
        }
        let speed = mgMenuSpeed(raw ?? -1)
        guard speed.unit != 0 else { return ("—", "Mbps") }
        return (String(format:"%.2f", speed.value), ["", "Mbps", "Gbps", "Tbps"][Int(speed.unit)])
    }

    // Draw once at the screen scale. Both the text and line share the same pixels.
    private func tile(_ metric: MenuMetric, width: CGFloat, ink: NSColor, line: NSColor, scale: Int) -> NSBitmapImageRep? {
        let w = Int(width)*scale, h = 20*scale
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:w, pixelsHigh:h,
            bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false,
            colorSpaceName:.deviceRGB, bitmapFormat:[], bytesPerRow:w*4, bitsPerPixel:32),
            let pixels = bitmap.bitmapData, let context = NSGraphicsContext(bitmapImageRep:bitmap),
            let rgb = line.usingColorSpace(.deviceRGB) else { return nil }
        memset(pixels,0,h*bitmap.bytesPerRow)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x:CGFloat(scale),y:CGFloat(scale))
        let attr:[NSAttributedString.Key:Any] = [.font:compact,.foregroundColor:ink,.kern:Self.tracking]
        (metric.name as NSString).draw(at:NSPoint(x:0,y:4),withAttributes:attr)
        (metric.value as NSString).draw(at:NSPoint(x:self.width(metric.name,compact)+1,y:4),withAttributes:attr)
        NSGraphicsContext.restoreGraphicsState()
        func byte(_ n: CGFloat) -> UInt8 { UInt8(clamping:Int((n*255).rounded())) }
        // Use the actual text coverage so short readings keep a short underline.
        let top = h - 3 * scale
        let stride = bitmap.bytesPerRow
        var first = w, last = -1
        for y in 0..<top {
            let row = pixels.advanced(by: y * stride)
            for x in 0..<w where row[4 * x + 3] != 0 {
                first = min(first, x)
                last = max(last, x)
            }
        }
        guard first <= last else { return nil }
        let red = byte(rgb.redComponent), green = byte(rgb.greenComponent), blue = byte(rgb.blueComponent)
        for y in top..<(h - scale) {
            let row = pixels.advanced(by: y * stride)
            for x in first...last {
                row[4 * x] = red
                row[4 * x + 1] = green
                row[4 * x + 2] = blue
                row[4 * x + 3] = 255
            }
        }
        bitmap.size = NSSize(width:width,height:20)
        return bitmap
    }

    func makeImage(appearance: NSAppearance, backingScale: CGFloat = 2) -> NSImage {
        // Resolve dynamic colors against the status button, not the dashboard.
        var ink = NSColor.black
        var colors = [Int32:NSColor]()
        appearance.performAsCurrentDrawingAppearance {
            ink = NSColor.labelColor.usingColorSpace(.deviceRGB) ?? .labelColor
            for (level, color) in [(Int32(1), NSColor.systemGreen), (2, .systemYellow), (4, .systemRed), (0, .systemGray)] {
                colors[level] = color.usingColorSpace(.deviceRGB) ?? color
            }
        }

        // Calculate all coordinates before constructing the lazy image.
        let geometry = layout
        let imageSize = size
        let widths = spans
        let scale = min(4,max(1,Int(backingScale.rounded())))
        let tiles: [NSBitmapImageRep?] = fields.enumerated().map { index, field in
            if field.name == "Power" { return nil }
            let cpu = field.name == "CPU"
            return tile(field,width:widths[index],ink:cpu ? .white : ink,
                        line:cpu ? .white : (colors[field.level] ?? .gray),scale:scale)
        }
        let metrics = fields
        let rates = rate
        let mainFont = large
        let netFont = small
        let useKbps = kbps
        let unitSlot = unitWidth
        let numericSlot = numberWidth
        let netGap = Self.netGap
        let tracking = Self.tracking
        let image = NSImage(size: imageSize, flipped: false) { _ in
            func text(_ value:String, _ font:NSFont, _ color:NSColor? = nil) -> NSAttributedString {
                NSAttributedString(string:value, attributes:[.font:font, .foregroundColor:color ?? ink, .kern:font.pointSize == 10 ? tracking : 0])
            }
            var x: CGFloat = 1
            for (index, metric) in metrics.enumerated() {
                let w = widths[index]
                defer { x += w + 3 }
                if metric.name == "Power" {
                    let watts = NSAttributedString(string:metric.value == "—" ? "— W" : metric.value,
                        attributes:[.font:mainFont,.foregroundColor:ink])
                    let y = ((imageSize.height-watts.size().height)*0.5*CGFloat(scale)).rounded()/CGFloat(scale)
                    watts.draw(at:NSPoint(x:x + floor(w - watts.size().width),y:y))
                    continue
                }
                if let raster = tiles[index] {
                    raster.draw(in:NSRect(x:x,y:0,width:w,height:20))
                }
            }
            if let rates {
                let arrowX = CGFloat(geometry.networkX) + 1
                let rightEdge = imageSize.width - 1
                let unitX = rightEdge - unitSlot
                func drawRate(_ direction:String, _ raw:Double?, _ y:CGFloat) {
                    let (value, unit) = MenuBadge.speed(raw, useKbps)
                    let numeric = text(value, netFont)
                    let scale = min(1, numericSlot / max(1, numeric.size().width))
                    let start = unitX - netGap - numeric.size().width * scale
                    let arrow = text(direction, netFont)
                    arrow.draw(at:NSPoint(x:arrowX, y:y))
                    NSGraphicsContext.saveGraphicsState()
                    let transform = NSAffineTransform()
                    transform.translateX(by:start, yBy:y)
                    transform.scaleX(by:scale, yBy:1)
                    transform.concat()
                    numeric.draw(at:.zero)
                    NSGraphicsContext.restoreGraphicsState()
                    let suffix = text(unit, netFont)
                    suffix.draw(at:NSPoint(x:unitX, y:y))
                }
                drawRate("↑", rates.up, 9.5)
                drawRate("↓", rates.down, 0.5)
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}

extension MenuBadge {
    // Runs on macOS via the actual release executable before DMG creation.
    static func runSelfTests() -> Bool {
        for kb in [false,true] {
            for factor in [1,2] {
                var positions = [Int]()
                for speed in [nil,0.0,0.01,1.2,12.3,123.45,999.99,1234.0,98765.0] as [Double?] {
                    let badge = MenuBadge(fields:[MenuMetric(name:"RAM",value:"70%",level:1)],rate:Rates(down:speed,up:speed),kbps:kb)
                    let img = badge.makeImage(appearance:NSAppearance(named:.darkAqua)!, backingScale:CGFloat(factor))
                    let w=Int(img.size.width)*factor, h=20*factor
                    guard let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bitmapFormat:[],bytesPerRow:w*4,bitsPerPixel:32), let bytes=rep.bitmapData, let ctx=NSGraphicsContext(bitmapImageRep:rep) else {return false}
                    memset(bytes,0,w*h*4)
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current=ctx
                    ctx.cgContext.scaleBy(x:CGFloat(factor),y:CGFloat(factor))
                    img.draw(at:.zero,from:.zero,operation:.copy,fraction:1)
                    NSGraphicsContext.restoreGraphicsState()
                    let start=(Int(badge.layout.networkX)+1)*factor
                    guard let x=(start..<w).first(where:{ x in (0..<h).contains { y in bytes[(y*w+x)*4+3] > 20 } }) else {return false}
                    positions.append(x-start)
                }
                guard Set(positions).count == 1, positions[0] <= factor * 2 else {
                    print("FAIL: unstable network arrows",kb,factor,positions)
                    return false
                }
                print("PASS: fixed arrows",kb ? "kbps":"Mbps",factor,positions)
            }
        }
        let names = ["Power", "CPU", "GPU", "RAM"]
        let percents = ["—", "0%", "9%", "10%", "99%", "100%"]
        let traffic = ["—", "0.00", "9.99", "99.99", "999.99", "1000.00", "9999.99", "10000.00", "10000000.00"]
        var checks = 0
        for scale in [1,2] {
            let sample = MenuBadge(fields:[MenuMetric(name:"Power",value:"8.5 W",level:0),
                MenuMetric(name:"CPU",value:"14%",level:1)],rate:Rates(down:0.11,up:0.07))
            guard let appearance = NSAppearance(named:.darkAqua),
                  sample.large == NSFont.menuBarFont(ofSize:0),
                  sample.makeImage(appearance:appearance,backingScale:CGFloat(scale)).cgImage(forProposedRect:nil,context:nil,hints:nil) != nil else { return false }
        }
        for scale in [1,2] {
            for key in ["CPU","GPU","RAM"] {
                for value in 0...100 {
                    let field = MenuMetric(name:key,value:String(value)+"%",level:1)
                    let badge = MenuBadge(fields:[field],rate:nil)
                    guard let raster = badge.tile(field,width:badge.spans[0],ink:.white,line:.green,scale:scale),
                          let bytes = raster.bitmapData else { return false }
                    let start = raster.pixelsHigh - 3*scale
                    func covered(_ x:Int,_ y:Int) -> Bool {
                        bytes[y*raster.bytesPerRow + x*4 + 3] != 0
                    }
                    let columns = (0..<raster.pixelsWide).filter { x in
                        (0..<start).contains { y in covered(x,y) }
                    }
                    guard let first = columns.first, let last = columns.last else { return false }
                    for y in start..<(start+2*scale) {
                        for x in 0..<raster.pixelsWide {
                            if covered(x,y) != (first...last).contains(x) {
                                print("FAIL: underline mismatch",key,value,scale)
                                return false
                            }
                        }
                    }
                    checks += 1
                }
            }
        }
        print("PASS: 606 AppKit text and underline pixel comparisons")
        for key in ["CPU","GPU","RAM"] {
            let widths = ["6%","62%","100%"].map { value in
                MenuBadge(fields:[MenuMetric(name:key,value:value,level:0)],rate:nil).size.width
            }
            guard widths[0] < widths[1], widths[1] < widths[2] else { return false }
        }
        guard speed(0.004,true).0 == "4.00", speed(300,true).0 == "300000",
              speed(nil,true).1 == "kbps", speed(1,false).1 == "Mbps" else { return false }
        for kbps in [false,true] {
        for mask in 1..<32 {
            let included = names.enumerated().filter { mask & (1 << $0.offset) != 0 }.map { $0.element }
            let net = mask & 16 != 0
            for percent in percents {
                for speed in traffic {
                    let badge = MenuBadge(fields:included.map { MenuMetric(name:$0, value:$0 == "Power" ? "—" : percent, level:1) },
                                          rate:net ? Rates(down:Double(speed), up:0) : nil, kbps:kbps)
                    let geometry = badge.layout
                    let (number, unit) = MenuBadge.speed(Double(speed),kbps)
                    let arrowEnd = CGFloat(geometry.networkX) + 1 + badge.arrowWidth
                    let numberStart = badge.size.width - 1 - badge.unitWidth - Self.netGap - (badge.numberWidth)
                    guard !net || arrowEnd + Self.netGap <= numberStart,
                          geometry.networkX == Double(badge.spans.reduce(0,+)) + Double(3 * max(0,included.count - (net ? 0 : 1))),
                          badge.width(number, badge.small) <= badge.numberWidth,
                          badge.width(unit, badge.small) <= badge.unitWidth else {
                        print("FAIL: menu width or text bounds, mask=\(mask), \(percent), \(speed)")
                        return false
                    }
                    checks += 1
                }
            }
        }
        var anchors = Set<Double>()
        for reading in ["—","8.5 W","32.0 W","123.4 W","500.0 W"] {
          for percent in percents {
            let sample = MenuBadge(fields:[MenuMetric(name:"RAM",value:percent,level:1),
                MenuMetric(name:"Power",value:reading,level:0)],rate:.waiting,kbps:kbps)
            let g = sample.layout
            let wattsX = Double(sample.spans[0]) + 3
            let span = Double(sample.width(reading == "—" ? "— W" : reading,sample.large))
            guard wattsX - Double(sample.spans[0]) == 3, g.networkX - wattsX - span >= 3 else { return false }
            anchors.insert(g.networkX)
            checks += 1
          }
        }
        guard anchors.count == 1 else { return false }
        let render = MenuBadge(fields:[MenuMetric(name:"CPU", value:"100%", level:1),
                                       MenuMetric(name:"GPU", value:"9%", level:2),
                                       MenuMetric(name:"RAM", value:"99%", level:4), MenuMetric(name:"Power", value:"123.4 W", level:0)],
                               rate:Rates(down:300, up:0.004), kbps:kbps)
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            guard let appearance = NSAppearance(named:name) else { return false }
            let image = render.makeImage(appearance:appearance)
            guard image.size == render.size, !image.isTemplate,
                  image.cgImage(forProposedRect:nil, context:nil, hints:nil) != nil else {
                print("FAIL: image rendering in \(name.rawValue)")
                return false
            }
            checks += 1
        }
        }
        print("PASS: \(checks) native layout and rendering checks")
        return true
    }
}
