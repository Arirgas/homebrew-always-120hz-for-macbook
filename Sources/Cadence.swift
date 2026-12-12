import Foundation

/// Counts distinct framebuffer timestamps observed over wall-clock time.
/// Never substitutes a mode's nominal rate or display-link callbacks.
struct FrameSample {
    let count: Int
    let seconds: Double
    let missedTime: Double
    let capturedAt: Date
    var frequency: Double { Double(count) / seconds }
    var reliable: Bool { count > 0 && seconds >= 2.9 && missedTime < seconds * 0.02 }
}

struct FrameCounter {
    private let start: Double
    private var polledAt: Double
    private var lastStamp: Double
    private var count = 0
    private var missedTime = 0.0
    private let shortestFrame: Double

    init(now: Double, stamp: Double, shortestFrame: Double) {
        start = now
        polledAt = now
        lastStamp = stamp
        self.shortestFrame = shortestFrame > 0 ? shortestFrame : 1 / 120
    }

    mutating func record(now: Double, stamp: Double) {
        let delay = now - polledAt
        if delay > shortestFrame { missedTime += delay }
        polledAt = now
        guard stamp.isFinite, stamp > 0 else { return }
        // The system can refine the timestamp of a single frame by a few microseconds.
        // Ignore small corrections and never infer skipped frames.
        if lastStamp > 0 {
            guard stamp - lastStamp >= shortestFrame / 4 else { return }
            count += 1
        }
        lastStamp = stamp
    }

    func finish(at end: Double) -> FrameSample {
        FrameSample(count: count, seconds: end - start, missedTime: missedTime, capturedAt: .now)
    }
}

enum RunState: Equatable {
    case disabled, suspended, disconnected, capped, fixed, active

    static func resolve(enabled: Bool, suspended: Bool, maximumFPS: Int?, variable: Bool) -> Self {
        guard enabled else { return .disabled }
        guard !suspended else { return .suspended }
        guard let maximumFPS else { return .disconnected }
        guard maximumFPS >= 120 else { return .capped }
        return variable ? .active : .fixed
    }
}
