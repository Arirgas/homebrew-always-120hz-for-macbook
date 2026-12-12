import Foundation

@main
struct LogicTest {
    static func main() {
        for fps in [24, 48, 60, 80, 120] {
            var counter = FrameCounter(now: 0, stamp: 10, shortestFrame: 1 / 120)
            for i in 1...1200 {
                let frame = i * fps / 400
                counter.record(now: Double(i) / 400, stamp: 10 + Double(frame) / Double(fps))
            }
            let sample = counter.finish(at: 3)
            precondition(sample.count == fps * 3 && sample.frequency == Double(fps) && sample.reliable)
        }
        var frozen = FrameCounter(now: 0, stamp: 10, shortestFrame: 1 / 120)
        for t in 1...1200 { frozen.record(now: Double(t) / 400, stamp: 10) }
        precondition(!frozen.finish(at: 3).reliable)
        var correction = FrameCounter(now: 0, stamp: 10, shortestFrame: 1 / 120)
        correction.record(now: 0.0025, stamp: 10.000001)
        correction.record(now: 0.005, stamp: 10.000002)
        correction.record(now: 0.01, stamp: 10.008333)
        precondition(correction.finish(at: 0.01).count == 1)
        var stalled = FrameCounter(now: 0, stamp: 10, shortestFrame: 1 / 120)
        stalled.record(now: 0.1, stamp: 10.1)
        precondition(!stalled.finish(at: 3).reliable)
        func state(_ fps: Int?, variable: Bool = true, enabled: Bool = true, suspended: Bool = false) -> RunState {
            RunState.resolve(enabled: enabled, suspended: suspended, maximumFPS: fps, variable: variable)
        }
        precondition(state(nil) == .disconnected)
        precondition(state(60) == .capped)
        precondition(state(120, variable: false) == .fixed)
        precondition(state(120) == .active)
        precondition(state(120, suspended: true) == .suspended)
        precondition(state(120, enabled: false) == .disabled)
        precondition(state(nil, enabled: false, suspended: true) == .disabled)
        print("PASS — frame counter, invalid samples, display and pause states")
    }
}
