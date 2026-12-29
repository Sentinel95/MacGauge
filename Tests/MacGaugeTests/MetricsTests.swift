import XCTest
@testable import MacGauge

final class MetricsTests: XCTestCase {
    func testCPU() {
        var cpu = CPUCounter()
        XCTAssertEqual(cpu.update([.max,0,0,0]), -1)
        XCTAssertEqual(cpu.update([0,1,2,0]), 50)
        XCTAssertEqual(cpu.update([0,1,2,0]), -1)
    }

    func testMemory() {
        for page in [4096.0,16384.0] {
            let m = MemoryReading(anon:100,purgeable:20,external:40,wired:30,compressed:10,pageSize:page)
            XCTAssertTrue(m.valid)
            XCTAssertEqual(m.used,120 * page)
            XCTAssertEqual(m.cached,60 * page)
            XCTAssertEqual(m.app,80 * page)
            XCTAssertEqual(m.compressed,10 * page)
            XCTAssertEqual(m.wired,30 * page)
            XCTAssertEqual(m.swap,-1)
            XCTAssertFalse(MemoryReading(anon:0,purgeable:1,external:0,wired:0,compressed:0,pageSize:page).valid)
        }
        XCTAssertEqual([0,1,2,3,4].map(mgPressure), [0,1,2,0,4])
    }

    func testSensors() {
        XCTAssertEqual(["pACC MTR Temp Sensor","CPU 1","GPU0","DRAM die","LPDDR5","CPU/GPU","SSD DRAM","VRAM","battery CPU"].map(mgSensor),[0,1,2,3,3,0,0,0,0])
        XCTAssertEqual([-1,0,69.99,70,84.99,85,130,.nan].map(mgHeat),[0,0,1,2,2,4,0,0])
        XCTAssertEqual(mgWatts(8500),8.5)
        XCTAssertEqual(mgWatts(500000),500)
        for bad in [0,-1,Double.nan,.infinity,500001] { XCTAssertLessThan(mgWatts(bad),0) }
    }

    func testClickWindow() {
        for ms in -1...500 {
            for count: UInt32 in 0...2 {
                for inside in [false,true] {
                    for modified in [false,true] {
                        XCTAssertEqual(mgSecondPress(Double(ms)/1000,count,inside,modified),
                                       (0...300).contains(ms) && count == 1 && inside && !modified)
                    }
                }
            }
        }
    }

    func testRates() {
        let speeds: [Double] = [0,9.99,99.99,999.99,999.995,1000,9999.99,10000,999990,1e6,1e7,1e9,-1,.nan,.infinity,1e30]
        XCTAssertEqual(speeds.map { mgMenuSpeed($0).unit },[1,1,1,1,2,2,2,2,2,3,3,0,0,0,0,0])
        XCTAssertEqual(mgRateMbps(1000,2),0.004)
        XCTAssertEqual(mgRateMbps(75_000_000,2),300)
        XCTAssertLessThan(mgRateMbps(1,0),0)
        let first = Counts(received:20,sent:30)
        let next = Counts(received:40,sent:60)
        XCTAssertNil(first.rates(from:next,seconds:2))
        XCTAssertNil(next.rates(from:first,seconds:15))
        XCTAssertEqual(next.rates(from:first,seconds:2)?.down,0.00008)
    }

    func testLayout() {
        for mask in 0..<32 {
            for watts in stride(from:20,through:60,by:10) {
                var spans = [CGFloat]()
                if mask & 1 != 0 { spans.append(CGFloat(watts)) }
                for bit in [2,4,8] where mask & bit != 0 { spans.append(50) }
                let net = mask & 16 != 0
                let layout = MenuLayout(spans:spans,networkWidth:net ? 64 : nil)
                let groups = spans.count + (net ? 1 : 0)
                let expected = spans.reduce(0,+) + CGFloat(max(0,groups-1)*3)
                XCTAssertEqual(layout.networkX,expected)
                XCTAssertEqual(layout.width,expected + (net ? 64 : 0))
            }
        }
    }

    func testOrdering() {
        for start in 0...2 {
            for dy in [-15.0,15.0,.nan] { XCTAssertEqual(mgDrop(start,dy),start) }
            XCTAssertEqual(mgDrop(start,-1000),0)
            XCTAssertEqual(mgDrop(start,1000),2)
            for end in 0...2 {
                XCTAssertEqual(mgDrop(start,Double(end-start)*32),end)
                var expected = [0,1,2]
                expected.remove(at:start)
                expected.insert(start,at:end)
                for i in 0...2 { XCTAssertEqual(expected[mgRank(i,start,end)],i) }
            }
        }
    }
}
