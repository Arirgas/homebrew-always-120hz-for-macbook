import AppKit

// Run with the main app closed. An existing animation could raise the baseline.
@main
@MainActor
final class DisplayTest: NSObject, NSApplicationDelegate {
    let driver = PixelDriver()
    let sampler = Sampler()
    var stage = 0

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let test = DisplayTest()
        app.delegate = test
        withExtendedLifetime(test) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        next()
    }

    func next() {
        guard let screen = NSScreen.laptopPanel else { print("No built-in screen"); exit(2) }
        let info = DisplayInfo(screen)
        guard info.variable, info.maximumFPS >= 120 else { print("Select ProMotion"); exit(2) }
        let modes = [false, true, true, false, true, false]
        guard stage < modes.count else {
            driver.stop()
            NSApp.terminate(nil)
            return
        }
        let active = modes[stage]
        if active {
            driver.start(on: info, bringForward: true)
        } else {
            driver.stop()
        }
        precondition(active == driver.running)
        sampler.begin(on: screen) { [self] result in
            print(active ? "ON " : "OFF", String(format: "%.2f updates/s, %d updates in %.3f s, valid=%d", result.frequency, result.count, result.seconds, result.reliable ? 1 : 0))
            fflush(stdout)
            stage += 1
            next()
        }
    }
}
