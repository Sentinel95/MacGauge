import SwiftUI
import Probe

enum MetricOrder {
    static let standard = ["CPU", "GPU", "RAM"]
    static func normalize(_ saved:[String]) -> [String] {
        let keys = saved.filter { $0 != "Power" }
        return keys.count == 3 && Set(keys) == Set(standard) ? keys : standard
    }
    static func load() -> [String] {
        normalize(UserDefaults.standard.stringArray(forKey:"metricOrder") ?? [])
    }
    static func display(_ keys:[String], power:Bool) -> [String] {
        power ? ["Power"] + keys : keys
    }
    static func test() -> Bool {
        for a in standard {
            for b in standard where b != a {
                let keys = [a,b] + standard.filter { $0 != a && $0 != b }
                for position in 0...3 {
                    var saved = keys
                    saved.insert("Power",at:position)
                    let migrated = normalize(saved)
                    guard migrated == keys, display(migrated,power:true) == ["Power"] + keys,
                          display(migrated,power:false) == keys else { return false }
                }
            }
        }
        print("PASS: 24 legacy orders with watts enabled and disabled")
        return true
    }
}

struct OrderRows: View {
    @Binding var order: [String]
    @GestureState private var drag: (String, CGFloat)? = nil

    private func destination(_ index:Int, _ dy:CGFloat) -> Int {
        Int(mgDrop(Int32(index), Double(dy)))
    }
    private func rank(_ i:Int, _ start:Int, _ end:Int) -> Int {
        Int(mgRank(Int32(i),Int32(start),Int32(end)))
    }
    private func move(_ start:Int, _ end:Int) {
        let original = order
        let indices = original.indices.sorted { rank($0,start,end) < rank($1,start,end) }
        order = indices.map { original[$0] }
    }
    private func offset(_ index:Int) -> CGFloat {
        guard let drag, let start = order.firstIndex(of:drag.0) else { return 0 }
        if start == index { return min(CGFloat(2-start)*32,max(-CGFloat(start)*32,drag.1)) }
        return CGFloat(rank(index,start,destination(start,drag.1))-index)*32
    }
    var body: some View {
        VStack(spacing:0) {
            ForEach(order,id: \.self) { name in
                let index = order.firstIndex(of:name) ?? 0
                HStack {
                    HStack {
                        Image(systemName:"line.3.horizontal").foregroundStyle(.secondary)
                        Text(name)
                        Spacer()
                    }
                    .frame(height:32)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:3,coordinateSpace:.global)
                        .updating($drag) { value,state,_ in state = (name,value.translation.height) }
                        .onEnded { value in move(index,destination(index,value.translation.height)) })
                    Button { move(index,index-1) } label: {
                        Image(systemName:"arrow.up").frame(width:24,height:24)
                    }.buttonStyle(.borderless).disabled(index == 0).help("Move " + name + " left")
                    Button { move(index,index+1) } label: {
                        Image(systemName:"arrow.down").frame(width:24,height:24)
                    }.buttonStyle(.borderless).disabled(index == order.count-1).help("Move " + name + " right")
                }
                .padding(.horizontal,8).frame(height:32)
                .background(RoundedRectangle(cornerRadius:6).fill(Color.accentColor.opacity(drag?.0 == name ? 0.2 : 0)))
                .offset(y:offset(index)).zIndex(drag?.0 == name ? 1 : 0)
            }
        }
        Button("Reset order") { order = MetricOrder.standard }
    }
}
