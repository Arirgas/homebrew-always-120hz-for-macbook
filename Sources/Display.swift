import AppKit
import QuartzCore

extension NSScreen {
    var directID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    static var laptopPanel: NSScreen? {
        screens.first { $0.directID != 0 && CGDisplayIsBuiltin($0.directID) != 0 }
    }
}

struct DisplayInfo: Equatable {
    let id: CGDirectDisplayID
    let frame: NSRect
    let scale: CGFloat
    let maximumFPS: Int
    let variable: Bool

    init(_ screen: NSScreen) {
        id = screen.directID
        frame = screen.frame
        scale = max(screen.backingScaleFactor, 1)
        let shortest = screen.minimumRefreshInterval
        let longest = screen.maximumRefreshInterval
        maximumFPS = shortest > 0 ? min(screen.maximumFramesPerSecond, Int((1 / shortest).rounded())) : screen.maximumFramesPerSecond
        variable = longest - shortest > 0.00001
    }
}

private final class PixelPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The compositor owns the animation. No per-frame work in the app process.
@MainActor
final class PixelDriver {
    private var panel: PixelPanel?
    private var dot: CALayer?
    private var current: DisplayInfo?

    var running: Bool {
        panel?.isVisible == true && dot?.animation(forKey: "refresh") != nil
    }

    func start(on screen: DisplayInfo, bringForward: Bool = false) {
        if current == screen, let panel, running {
            if bringForward || !panel.isOnActiveSpace || !panel.occlusionState.contains(.visible) {
                panel.orderFrontRegardless()
            }
            return
        }
        stop()
        let box = NSRect(x: screen.frame.midX.rounded() + min(100, (screen.frame.width / 4).rounded()),
                         y: screen.frame.minY + 1, width: 2, height: 2)
        let window = PixelPanel(contentRect: box, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        window.setFrame(box, display: false)
        window.isReleasedWhenClosed = false
        window.isFloatingPanel = true
        window.level = .statusBar
        window.hidesOnDeactivate = false
        window.canHide = false
        window.setAccessibilityElement(false)
        window.isExcludedFromWindowsMenu = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.animationBehavior = .none
        window.ignoresMouseEvents = true
        window.isMovable = false
        window.isRestorable = false
        window.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary,
                                     .stationary, .ignoresCycle]
        let surface = NSView(frame: NSRect(origin: .zero, size: box.size))
        surface.wantsLayer = true
        surface.setAccessibilityElement(false)
        window.contentView = surface

        let pixel = CALayer()
        pixel.contentsScale = screen.scale
        pixel.frame = CGRect(x: 0, y: 0, width: 1 / screen.scale, height: 1 / screen.scale)
        let dark = CGColor(gray: 0, alpha: 0.025)
        let light = CGColor(gray: 1, alpha: 0.025)
        pixel.backgroundColor = dark
        surface.layer?.addSublayer(pixel)
        window.orderFrontRegardless()

        // Nonzero alpha and an actual color change keep the compositing work visible to macOS.
        let pulse = CABasicAnimation(keyPath: "backgroundColor")
        pulse.fromValue = dark
        pulse.toValue = light
        pulse.duration = 0.04
        pulse.autoreverses = true
        pulse.timingFunction = CAMediaTimingFunction(name: .linear)
        pulse.repeatCount = .infinity
        pulse.preferredFrameRateRange = CAFrameRateRange(minimum: 120, maximum: 120, preferred: 120)
        pixel.add(pulse, forKey: "refresh")

        panel = window
        dot = pixel
        current = screen
    }

    func stop() {
        dot?.removeAllAnimations()
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
        dot = nil
        current = nil
    }
}

/// Short, on-demand reads. A display link would itself request frames and bias the comparison.
@MainActor
final class Sampler: NSObject {
    private var timer: Timer?
    private var screen: NSScreen?
    private var counter: FrameCounter?
    private var finishAt = 0.0
    private var completion: ((FrameSample) -> Void)?

    func begin(on screen: NSScreen, completion: @escaping (FrameSample) -> Void) {
        cancel()
        self.screen = screen
        self.completion = completion
        // Let popover, button and switch animations settle before taking the first reading.
        let settle = Timer(timeInterval: 1, target: self, selector: #selector(startSampling), userInfo: nil, repeats: false)
        timer = settle
        RunLoop.main.add(settle, forMode: .common)
    }

    @objc private func startSampling() {
        guard let screen else { return }
        let now = CACurrentMediaTime()
        counter = FrameCounter(now: now, stamp: screen.lastDisplayUpdateTimestamp, shortestFrame: screen.minimumRefreshInterval)
        finishAt = now + 3
        let poll = Timer(timeInterval: 0.0025, target: self, selector: #selector(read), userInfo: nil, repeats: true)
        timer = poll
        RunLoop.main.add(poll, forMode: .common)
    }

    @objc private func read() {
        guard let screen else { return }
        let now = CACurrentMediaTime()
        counter?.record(now: now, stamp: screen.lastDisplayUpdateTimestamp)
        guard now >= finishAt, let sample = counter?.finish(at: now) else { return }
        let done = completion
        cancel()
        done?(sample)
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        counter = nil
        screen = nil
        completion = nil
    }
}
