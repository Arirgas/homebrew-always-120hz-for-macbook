import AppKit

/// Real, read-only telemetry with the same four stages as the app. Quit Always 120Hz for MacBook first.
@main @MainActor
final class PowerDisplayTest: NSObject, NSApplicationDelegate {
    private let driver = PixelDriver()
    private var trial: PowerTrial!
    private var display: DisplayInfo!
    private var timer: Timer?
    private var lowPower = false
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let test = PowerDisplayTest()
        app.delegate = test
        withExtendedLifetime(test) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        guard NSWorkspace.shared.runningApplications.allSatisfy({ $0.bundleIdentifier != "app.pulse120.macos" && $0.executableURL?.lastPathComponent != "Always120Hz" }),
              let screen = NSScreen.laptopPanel, let power = PowerReading.read() else {
            print("Quit Always 120Hz for MacBook and use a MacBook with power telemetry."); exit(2)
        }
        display = DisplayInfo(screen)
        guard display.variable, display.maximumFPS >= 120 else { print("Select ProMotion."); exit(2) }
        lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        trial = PowerTrial(start: power, enabled: true)
        driver.start(on: display)
        print("Source", power.source.rawValue, "Waiting for a fresh counter.")
        fflush(stdout)
        timer = Timer.scheduledTimer(timeInterval: 2, target: self, selector: #selector(step), userInfo: nil, repeats: true)
    }

    @objc private func step() {
        do {
            guard display == NSScreen.laptopPanel.map(DisplayInfo.init),
                  lowPower == ProcessInfo.processInfo.isLowPowerModeEnabled,
                  let power = PowerReading.read() else { throw PowerIssue.interrupted }
            let previous = trial.stage
            if let result = try trial.record(power) {
                driver.stop()
                print("on", result.on, "off", result.off, "delta", result.difference, "W", result.percent, "%, noisy", result.noisy)
                print("Elapsed seconds", result.duration)
                fflush(stdout)
                NSApp.terminate(nil)
            } else if previous != trial.stage {
                if trial.pixelEnabled { driver.start(on: display) } else { driver.stop() }
                print("Stage", trial.stage, trial.pixelEnabled ? "ON" : "OFF", Int(trial.elapsed), "s")
                fflush(stdout)
            }
        } catch {
            driver.stop()
            print("Trial stopped:", error)
            exit(2)
        }
    }
}
