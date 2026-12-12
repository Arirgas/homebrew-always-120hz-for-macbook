import AppKit

@main @MainActor
struct LifecycleTest {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        guard let screen = NSScreen.laptopPanel, DisplayInfo(screen).variable, screen.maximumFramesPerSecond >= 120 else {
            print("SKIP — requires built-in display with ProMotion enabled")
            return
        }
        let name = "local.always-120hz.test." + UUID().uuidString
        let preferences = UserDefaults(suiteName: name)!
        defer { preferences.removePersistentDomain(forName: name) }
        var reading: PowerReading? = PowerReading(source: .battery, sum: -100000, count: 10, uptime: 10)
        let model = RefreshModel(preferences: preferences, readPower: { reading })
        func check(_ expected: RunState) {
            let pixels = app.windows.filter { $0.isVisible && $0 is NSPanel && $0.frame.size == NSSize(width: 2, height: 2) }
            precondition(model.state == expected)
            precondition(pixels.count == (expected == .active ? 1 : 0))
            for window in pixels {
                precondition(window.ignoresMouseEvents && !window.canBecomeKey && !window.canBecomeMain)
                precondition(window.collectionBehavior.contains([.fullScreenAuxiliary, .canJoinAllSpaces, .canJoinAllApplications]))
                precondition(window.screen?.directID == screen.directID)
                let layer = window.contentView!.layer!.sublayers!.first!
                precondition(layer.frame.width * screen.backingScaleFactor == 1)
                precondition(layer.frame.height * screen.backingScaleFactor == 1)
                let animation = layer.animation(forKey: "refresh")!
                precondition(animation.preferredFrameRateRange.minimum == 120)
                precondition(animation.preferredFrameRateRange.maximum == 120)
            }
        }
        model.start()
        check(.active)
        model.panelDidOpen()
        precondition(model.measuring)
        model.receive(NSWorkspace.screensDidSleepNotification)
        check(.suspended)
        precondition(!model.measuring)
        model.receive(NSWorkspace.willSleepNotification)
        model.receive(NSWorkspace.screensDidWakeNotification)
        check(.suspended)
        model.receive(NSWorkspace.didWakeNotification)
        check(.active)
        model.panelDidClose()
        precondition(!model.measuring)
        model.receive(NSWorkspace.sessionDidResignActiveNotification)
        check(.suspended)
        model.receive(NSWorkspace.sessionDidBecomeActiveNotification)
        check(.active)
        model.setEnabled(false)
        model.receive(NSWorkspace.activeSpaceDidChangeNotification)
        model.receive(NSApplication.didChangeScreenParametersNotification)
        check(.disabled)
        precondition(!RefreshModel(preferences: preferences).enabled)
        model.setEnabled(true)
        for _ in 1...4 {
            model.receive(NSWorkspace.activeSpaceDidChangeNotification)
            model.receive(NSApplication.didChangeScreenParametersNotification)
            check(.active)
        }
        precondition(RefreshModel(preferences: preferences).enabled)
        model.setLanguage(.english)
        precondition(model.summary.hasPrefix("Active") || model.lowPower)
        precondition(RefreshModel(preferences: preferences).language == .english)
        model.setLanguage(.russian)
        precondition(model.summary.hasPrefix("Активно") || model.lowPower)
        if !model.lowPower {
            model.openComparison()
            model.beginTrial()
            precondition(model.testing && !model.measuring)
            model.panelDidClose()
            precondition(model.testing)
            model.receive(NSWorkspace.screensDidSleepNotification)
            precondition(!model.testing && model.powerIssue == .interrupted)
            model.receive(NSWorkspace.screensDidWakeNotification)
            check(.active)
            model.setEnabled(false)
            model.beginTrial()
            check(.disabled)
            reading = PowerReading(source: .adapter, sum: 123000, count: 50, uptime: 65)
            model.pollPower()
            precondition(!model.testing && model.powerIssue == .powerChanged)
            check(.disabled)
            model.beginTrial()
            model.cancelTrial()
            precondition(!model.testing && model.powerIssue == .cancelled)
            model.beginTrial()
            for step in 1...5 {
                reading = PowerReading(source: .adapter, sum: 123000 + Int64(step) * 600000, count: Int64(step + 1) * 50,
                                       uptime: 65 + Double(step) * 55)
                model.pollPower()
                check((step == 2 || step == 3) ? .active : .disabled)
                precondition(preferences.bool(forKey: "paused"))
            }
            precondition(model.result?.valid == true && !model.testing)
            precondition(RefreshModel(preferences: preferences).result?.onWatts == 12)
            model.forgetResult()
            precondition(RefreshModel(preferences: preferences).result == nil)
            model.setEnabled(true)
        }
        model.stop()
        precondition(!app.windows.contains { $0.isVisible && $0 is NSPanel && $0.frame.width == 2 })
        print("PASS — pixel geometry, window flags, simulated sleep/wake, user switch, mode changes, pause, cleanup")
    }
}
