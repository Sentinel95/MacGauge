import Foundation
import Darwin

// Optional private IOKit APIs. A missing symbol disables temperature readings only.
// The sampler owns one client and re-enumerates services to handle sleep and wake.
final class TemperatureProbe {
    typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    typealias Match = @convention(c) (CFTypeRef,CFDictionary) -> Void
    typealias Services = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    typealias Property = @convention(c) (CFTypeRef,CFString) -> Unmanaged<CFTypeRef>?
    typealias Event = @convention(c) (CFTypeRef,Int32,Int64,Int32) -> Unmanaged<CFTypeRef>?
    typealias Value = @convention(c) (CFTypeRef,Int32) -> Double

    private let client: CFTypeRef
    private let services: Services
    private let property: Property
    private let event: Event
    private let value: Value

    init?() {
        // IOKit is linked for the lifetime of the app.
        func resolve<T>(_ name: String, _ type:T.Type) -> T? {
            guard let address = dlsym(UnsafeMutableRawPointer(bitPattern:-2), name) else { return nil }
            return unsafeBitCast(address,to:type)
        }
        guard let create = resolve("IOHIDEventSystemClientCreate",Create.self),
              let match = resolve("IOHIDEventSystemClientSetMatching",Match.self),
              let services = resolve("IOHIDEventSystemClientCopyServices",Services.self),
              let property = resolve("IOHIDServiceClientCopyProperty",Property.self),
              let event = resolve("IOHIDServiceClientCopyEvent",Event.self),
              let value = resolve("IOHIDEventGetFloatValue",Value.self),
              let client = create(nil)?.takeRetainedValue() else { return nil }
        self.client = client
        self.services = services
        self.property = property
        self.event = event
        self.value = value
        match(client, ["PrimaryUsagePage":0xff00,"PrimaryUsage":5] as CFDictionary)
    }

    func readings() -> [(String,Double)] {
        guard let list = services(client)?.takeRetainedValue() else { return [] }
        var readings = [(String,Double)]()
        for service in list as NSArray {
            let object = service as AnyObject
            guard let sample = event(object,15,0,0)?.takeRetainedValue() else { continue }
            let degrees = value(sample,15 << 16)
            guard degrees > 0, degrees < 130,
                  let label = property(object,"Product" as CFString)?.takeRetainedValue() as? String else { continue }
            readings.append((label,degrees))
        }
        return readings
    }
}
