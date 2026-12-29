import Foundation
import Darwin

struct CPUCounter {
    private var previous: [UInt32]?

    mutating func sample() -> Double {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var load = host_cpu_load_info_data_t()
        var n = mach_msg_type_number_t(MemoryLayout.size(ofValue: load) / MemoryLayout<integer_t>.stride)
        let count = Int(n)
        let status = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: count) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n)
            }
        }
        guard status == KERN_SUCCESS else { return -1 }
        let t = load.cpu_ticks
        return update([t.0, t.1, t.2, t.3])
    }

    mutating func update(_ ticks: [UInt32]) -> Double {
        defer { previous = ticks }
        guard let old = previous, ticks.count == 4, old.count == 4 else { return -1 }
        let delta = zip(ticks,old).map { Double($0 &- $1) }
        let total = delta.reduce(0,+)
        return total > 0 ? 100 * (total - delta[Int(CPU_STATE_IDLE)]) / total : -1
    }
}

struct MemoryReading {
    var app = 0.0, wired = 0.0, compressed = 0.0, cached = 0.0, swap = -1.0
    var pressure: Int32 = 0
    var valid = false
    var used: Double { app + wired + compressed }

    init() {}
    init(anon: UInt32, purgeable: UInt32, external: UInt32, wired: UInt32, compressed: UInt32, pageSize: Double) {
        guard pageSize > 0, purgeable <= anon else { return }
        app = Double(anon - purgeable) * pageSize
        self.wired = Double(wired) * pageSize
        self.compressed = Double(compressed) * pageSize
        cached = (Double(external) + Double(purgeable)) * pageSize
        valid = true
    }
}

func readMemory() -> MemoryReading {
    let host = mach_host_self()
    defer { mach_port_deallocate(mach_task_self_,host) }
    var vm = vm_statistics64_data_t()
    var n = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.stride)
    let count = Int(n)
    var m = MemoryReading()
    let status = withUnsafeMutablePointer(to: &vm) {
        $0.withMemoryRebound(to: integer_t.self, capacity: count) {
            host_statistics64(host, HOST_VM_INFO64, $0, &n)
        }
    }
    if status == KERN_SUCCESS {
        m = MemoryReading(anon:vm.internal_page_count, purgeable:vm.purgeable_count,
                          external:vm.external_page_count, wired:vm.wire_count,
                          compressed:vm.compressor_page_count, pageSize:Double(getpagesize()))
    }
    var swap = xsw_usage()
    var size = MemoryLayout.size(ofValue:swap)
    if sysctlbyname("vm.swapusage",&swap,&size,nil,0) == 0 { m.swap = Double(swap.xsu_used) }
    size = MemoryLayout<Int32>.size
    var level: Int32 = 0
    if sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&size,nil,0) == 0 { m.pressure = level }
    return m
}

func networkCounters() -> [String:Counts] {
    var mib: [Int32] = [CTL_NET,PF_ROUTE,0,0,NET_RT_IFLIST2,0]
    var size = 0
    guard sysctl(&mib,6,nil,&size,nil,0) == 0, size > 0 else { return [:] }
    var bytes = [UInt8](repeating:0,count:size)
    return bytes.withUnsafeMutableBytes { buffer in
        guard sysctl(&mib,6,buffer.baseAddress,&size,nil,0) == 0, size <= buffer.count else { return [:] }
        var result = [String:Counts]()
        var pos = 0
        while size - pos >= 4 {
            let length = Int(buffer.loadUnaligned(fromByteOffset:pos,as:UInt16.self))
            guard length >= 4, length <= size - pos else { break }
            defer { pos += length }
            guard buffer[pos+3] == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size else { continue }
            let h = buffer.loadUnaligned(fromByteOffset:pos, as:if_msghdr2.self)
            var name = [CChar](repeating:0,count:Int(IF_NAMESIZE))
            guard h.ifm_flags & IFF_UP != 0, if_indextoname(UInt32(h.ifm_index),&name) != nil else { continue }
            let key = String(cString:name)
            if key.hasPrefix("en") {
                result[key] = Counts(received:h.ifm_data.ifi_ibytes,sent:h.ifm_data.ifi_obytes)
            }
        }
        return result
    }
}
