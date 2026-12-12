import Foundation
import IOKit

enum PowerSource: String, Codable {
    case battery, adapter
}

/// Each reading is a running sum of milliwatt samples and the corresponding count.
/// The battery discharge counter on Apple silicon may be a signed 64-bit value.
struct PowerReading {
    let source: PowerSource
    let sum: Int64
    let count: Int64
    let uptime: TimeInterval

    static func read() -> Self? {
        let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard battery != 0 else { return nil }
        defer { IOObjectRelease(battery) }
        func property(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(battery, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        guard let external = property("ExternalConnected") as? NSNumber,
              let data = property("PowerTelemetryData") as? [String: NSNumber] else { return nil }
        return decode(data, pluggedIn: external.boolValue, now: ProcessInfo.processInfo.systemUptime)
    }

    static func decode(_ data: [String: NSNumber], pluggedIn: Bool, now: Double) -> Self? {
        let prefix = pluggedIn ? "SystemLoad" : "BatteryDischarge"
        guard let sum = data["Accumulated" + prefix]?.int64Value,
              let count = data[prefix + "AccumulatorCount"]?.int64Value, count >= 0 else { return nil }
        return Self(source: pluggedIn ? .adapter : .battery, sum: sum, count: count, uptime: now)
    }

    func watts(since earlier: Self) -> Double? {
        guard source == earlier.source, earlier.count >= 0, count > earlier.count else { return nil }
        let (delta, overflow) = sum.subtractingReportingOverflow(earlier.sum)
        guard !overflow, delta != 0, source == .battery || delta > 0 else { return nil }
        if source == .battery && earlier.sum != 0 && (delta < 0) != (earlier.sum < 0) { return nil }
        let watts = abs(Double(delta)) / Double(count - earlier.count) / 1000
        guard watts.isFinite, (0.05...300).contains(watts) else { return nil }
        return watts
    }
}

struct PowerResult: Codable {
    let source: PowerSource
    let on: [Double]
    let off: [Double]
    let duration: Double
    let date: Date

    var valid: Bool {
        on.count == 2 && off.count == 2 && duration > 0 && (on + off).allSatisfy { (0.05...300).contains($0) }
    }
    var onWatts: Double { on.reduce(0, +) / 2 }
    var offWatts: Double { off.reduce(0, +) / 2 }
    var difference: Double { onWatts - offWatts }
    var percent: Double { difference / offWatts * 100 }
    var noisy: Bool {
        guard valid else { return true }
        let spread = max(abs(on[0] - on[1]), abs(off[0] - off[1]))
        let opposite = (on[0] - off[0]) * (on[1] - off[1]) <= 0
        return opposite || spread >= max(0.1, abs(difference) / 2) || abs(difference) < 0.1
    }
}

enum PowerIssue: Error {
    case unavailable, powerChanged, stale, interrupted, cancelled
}

/// Wait for a new hardware snapshot, then compare A-B-B-A. Pairing symmetric
/// windows reduces bias from a gradual rise or fall in background load.
struct PowerTrial {
    let source: PowerSource
    private let initial: Bool
    private let started: Double
    private var anchor: PowerReading
    private var last: PowerReading
    private(set) var stage = 0
    private(set) var elapsed = 0.0
    private var on: [Double] = []
    private var off: [Double] = []

    init(start: PowerReading, enabled: Bool) {
        source = start.source
        initial = enabled
        started = start.uptime
        anchor = start
        last = start
    }

    var pixelEnabled: Bool { stage == 2 || stage == 3 ? !initial : initial }

    mutating func record(_ current: PowerReading) throws -> PowerResult? {
        guard current.source == source else { throw PowerIssue.powerChanged }
        elapsed = current.uptime - started
        guard elapsed >= 0, elapsed < 600, current.uptime - last.uptime < 135,
              current.count >= last.count else { throw PowerIssue.stale }
        // Re-reading an unchanged registry snapshot is not another sample.
        guard current.count != last.count else { return nil }
        last = current
        if stage == 0 {
            anchor = current
            stage = 1
            return nil
        }
        guard current.uptime - anchor.uptime >= 45 else { return nil }
        guard let watts = current.watts(since: anchor) else { throw PowerIssue.stale }
        if pixelEnabled { on.append(watts) } else { off.append(watts) }
        anchor = current
        if stage == 4 {
            return PowerResult(source: source, on: on, off: off, duration: elapsed, date: .now)
        }
        stage += 1
        return nil
    }
}
