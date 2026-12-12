import Foundation

@main
struct PowerTest {
    static func main() throws {
        precondition(Language.system.resolved(["ru-FI", "en"]) == .russian)
        precondition(Language.system.resolved(["en_GB"]) == .english)
        precondition(Language.system.resolved(["el"]) == .english)
        precondition(Language.russian.resolved(["en"]) == .russian)
        precondition(Strings(.english).watts(1.25).contains("."))
        precondition(Strings(.russian).watts(1.25).contains(","))
        let data: [String: NSNumber] = ["AccumulatedSystemLoad": 140000, "SystemLoadAccumulatorCount": 10,
                                     "AccumulatedBatteryDischarge": NSNumber(value: UInt64(bitPattern: -70000)),
                                     "BatteryDischargeAccumulatorCount": 7]
        let battery = PowerReading.decode(data, pluggedIn: false, now: 0)!
        let adapter = PowerReading.decode(data, pluggedIn: true, now: 0)!
        precondition(battery.sum == -70000 && battery.count == 7 && battery.source == .battery)
        precondition(adapter.sum == 140000 && adapter.count == 10 && adapter.source == .adapter)
        precondition(PowerReading.decode([:], pluggedIn: true, now: 12) == nil)
        for start in [battery, adapter] {
            for initial in [true, false] {
                var test = PowerTrial(start: start, enabled: initial)
                var result: PowerResult?
                var sum = start.sum
                let order = [initial, initial, !initial, !initial, initial]
                for i in 0..<5 {
                    precondition(test.pixelEnabled == order[i])
                    let draw: Int64 = i == 0 ? 25000 : test.pixelEnabled ? 12000 : 10000
                    sum += 50 * draw * (start.source == .battery ? -1 : 1)
                    let now = Double(i + 1) * 55
                    let read = PowerReading(source: start.source, sum: sum, count: start.count + Int64((i+1)*50), uptime: now)
                    result = try test.record(read)
                    if i < 4 {
                        precondition(result == nil)
                        let duplicate = try test.record(read)
                        precondition(duplicate == nil && test.stage == i + 1)
                    }
                }
                let done = result!
                precondition(done.valid && !done.noisy && done.onWatts == 12 && done.offWatts == 10)
                precondition(done.percent == 20 && done.difference == 2 && done.duration == 275)
            }
        }
        let noisy = PowerResult(source: .adapter, on: [6, 14], off: [9, 8], duration: 240, date: .now)
        precondition(noisy.noisy)
        let decrease = PowerResult(source: .battery, on: [8, 8], off: [10, 10], duration: 240, date: .now)
        precondition(decrease.percent == -20 && decrease.difference == -2)
        var stale = PowerTrial(start: battery, enabled: false)
        do {
            _ = try stale.record(PowerReading(source: .battery, sum: -70000, count: 7, uptime: 140))
            preconditionFailure("Stale power counters")
        } catch PowerIssue.stale {}
        do {
            _ = try stale.record(adapter)
            preconditionFailure("Power source changed")
        } catch PowerIssue.powerChanged {}
        print("PASS — locale choices, power sources, paired windows, noise, stale telemetry and interrupted tests")
    }
}
