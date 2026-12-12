import AppKit
import Combine
import ServiceManagement

@MainActor
final class RefreshModel: NSObject, ObservableObject {
    @Published private(set) var enabled: Bool
    @Published private(set) var language: Language
    @Published private(set) var state: RunState = .disconnected
    @Published private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Published private(set) var display: DisplayInfo?
    @Published private(set) var measuring = false
    @Published private(set) var sample: FrameSample?
    @Published private(set) var loginStatus = SMAppService.mainApp.status
    @Published private(set) var loginError = false
    @Published private(set) var trial: PowerTrial?
    @Published private(set) var powerIssue: PowerIssue?
    @Published private(set) var result: PowerResult?
    @Published private(set) var availableSource: PowerSource?
    var onStateChange: (() -> Void)?

    private let preferences: UserDefaults
    private let readPower: () -> PowerReading?
    private let driver = PixelDriver()
    private let sampler = Sampler()
    private var screenSleeping = false
    private var computerSleeping = false
    private var away = false
    private var healthCheck: Timer?
    private var trialTimer: Timer?
    private var panelOpen = false
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(preferences: UserDefaults = .standard, readPower: @escaping () -> PowerReading? = PowerReading.read) {
        self.preferences = preferences
        self.readPower = readPower
        self.enabled = !preferences.bool(forKey: "paused")
        self.language = Language(rawValue: preferences.string(forKey: "language") ?? "") ?? .system
        if let data = preferences.data(forKey: "powerResult"),
           let saved = try? JSONDecoder().decode(PowerResult.self, from: data), saved.valid { result = saved }
        super.init()
    }

    var t: Strings { Strings(language) }
    var testing: Bool { trial != nil }
    var pixelRequested: Bool { trial?.pixelEnabled ?? enabled }
    private var suspended: Bool { screenSleeping || computerSleeping || away }
    var canMeasure: Bool { display != nil && !suspended && !testing }
    var canCompare: Bool {
        canMeasure && (display?.maximumFPS ?? 0) >= 120 && display?.variable == true && !lowPower
    }
    var limited: Bool {
        enabled && (lowPower || [.disconnected, .capped].contains(state))
    }

    var summary: String {
        if testing { return pixelRequested ? t("Testing · animation on", "Тест · анимация включена") : t("Testing · animation off", "Тест · анимация выключена") }
        switch state {
        case .disabled: return t("Paused", "На паузе")
        case .suspended: return t("Display asleep", "Экран выключен")
        case .disconnected: return t("No built-in display", "Нет встроенного дисплея")
        case .capped: return t("Select ProMotion", "Выберите ProMotion")
        case .fixed: return t("Fixed refresh rate", "Фиксированная частота")
        case .active: return lowPower ? t("Low Power Mode", "Энергосбережение") : t("Active · ProMotion", "Активно · ProMotion")
        }
    }

    var hint: String? {
        switch state {
        case .capped:
            return t("Select ProMotion for the built-in display to enable 120 Hz.",
                     "Для 120 Гц выберите ProMotion в настройках встроенного дисплея.")
        case .disconnected:
            return t("The animation will resume when the built-in display is available.",
                     "Режим возобновится, когда станет доступен экран MacBook.")
        case .active where lowPower:
            return t("Low Power Mode may limit the refresh rate. The app still requests 120 Hz.",
                     "Энергосбережение может ограничить частоту. Запрос 120 Гц остаётся включён.")
        case .active where sample?.reliable == true && (sample?.frequency ?? 120) < 110 && !measuring:
            return t("Below target. Check system load and power settings.",
                     "Замер ниже цели. На частоту влияют нагрузка и настройки питания.")
        default: return nil
        }
    }

    func setLanguage(_ choice: Language) {
        language = choice
        preferences.set(choice.rawValue, forKey: "language")
        onStateChange?()
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, names: [
            NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification,
            NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
            NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ])
        observe(.default, names: [NSApplication.didChangeScreenParametersNotification,
                                  NSApplication.didUnhideNotification, .NSProcessInfoPowerStateDidChange])
        reconcile()
    }

    private func observe(_ center: NotificationCenter, names: [Notification.Name]) {
        for name in names {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.receive(name) }
            }
            observers.append((center, token))
        }
    }

    func receive(_ name: Notification.Name) {
        switch name {
        case NSWorkspace.screensDidSleepNotification: screenSleeping = true
        case NSWorkspace.screensDidWakeNotification: screenSleeping = false
        case NSWorkspace.willSleepNotification: computerSleeping = true
        case NSWorkspace.didWakeNotification: computerSleeping = false
        case NSWorkspace.sessionDidResignActiveNotification: away = true
        case NSWorkspace.sessionDidBecomeActiveNotification: away = false
        default: break
        }
        reconcile(bringForward: true)
    }

    func setEnabled(_ value: Bool) {
        if testing { endTrial(.cancelled) }
        enabled = value
        preferences.set(!value, forKey: "paused")
        reconcile()
    }

    private func reconcile(bringForward: Bool = false) {
        let newDisplay = NSScreen.laptopPanel.map(DisplayInfo.init)
        let power = ProcessInfo.processInfo.isLowPowerModeEnabled
        if testing && (suspended || newDisplay != display || power != lowPower) {
            clearTrial(.interrupted)
        }
        let next = RunState.resolve(enabled: pixelRequested, suspended: suspended, maximumFPS: newDisplay?.maximumFPS,
                                    variable: newDisplay?.variable ?? false)
        let changed = next != state || display != newDisplay || power != lowPower
        if changed {
            state = next
            display = newDisplay
            lowPower = power
            cancelMeasurement()
            sample = nil
        }
        if next == .active, let screen = newDisplay {
            driver.start(on: screen, bringForward: bringForward)
            if healthCheck == nil {
                let check = Timer(timeInterval: 30, target: self, selector: #selector(recheck), userInfo: nil, repeats: true)
                check.tolerance = 4
                RunLoop.main.add(check, forMode: .common)
                healthCheck = check
            }
        } else {
            driver.stop()
            healthCheck?.invalidate()
            healthCheck = nil
        }
        if changed {
            onStateChange?()
            if panelOpen { measure() }
        }
    }

    @objc private func recheck() { reconcile() }

    func panelDidOpen() {
        loginStatus = SMAppService.mainApp.status
        if loginStatus == .enabled { loginError = false }
        reconcile()
        panelOpen = true
        if sample == nil || (sample?.capturedAt.timeIntervalSinceNow ?? 0) < -15 {
            measure()
        }
    }

    func panelDidClose() {
        panelOpen = false
        cancelMeasurement()
    }

    func measure() {
        guard canMeasure, !measuring, let screen = NSScreen.laptopPanel else { return }
        measuring = true
        sampler.begin(on: screen) { [weak self] result in
            self?.sample = result
            self?.measuring = false
        }
    }

    private func cancelMeasurement() {
        sampler.cancel()
        measuring = false
    }

    func openComparison() {
        panelDidClose()
        availableSource = readPower()?.source
    }

    func beginTrial() {
        guard !testing else { return }
        reconcile()
        guard canCompare else { powerIssue = .interrupted; return }
        guard let reading = readPower() else { powerIssue = .unavailable; return }
        cancelMeasurement()
        sample = nil
        powerIssue = nil
        availableSource = reading.source
        trial = PowerTrial(start: reading, enabled: enabled)
        let tick = Timer(timeInterval: 2, target: self, selector: #selector(pollPower), userInfo: nil, repeats: true)
        tick.tolerance = 0.2
        trialTimer = tick
        RunLoop.main.add(tick, forMode: .common)
        onStateChange?()
    }

    @objc func pollPower() {
        guard testing else { return }
        reconcile()
        guard var current = trial else { return }
        guard let reading = readPower() else { endTrial(.unavailable); return }
        availableSource = reading.source
        do {
            if let report = try current.record(reading) {
                guard report.valid else { endTrial(.stale); return }
                result = report
                if let data = try? JSONEncoder().encode(report) {
                    preferences.set(data, forKey: "powerResult")
                }
                endTrial(nil)
            } else {
                let changed = trial?.pixelEnabled != current.pixelEnabled
                trial = current
                if changed { reconcile() }
            }
        } catch { endTrial(error as? PowerIssue ?? .unavailable) }
    }

    func cancelTrial() { if testing { endTrial(.cancelled) } }
    func forgetResult() {
        result = nil
        preferences.removeObject(forKey: "powerResult")
        powerIssue = nil
    }
    private func clearTrial(_ issue: PowerIssue?) {
        trialTimer?.invalidate()
        trialTimer = nil
        trial = nil
        powerIssue = issue
    }
    private func endTrial(_ issue: PowerIssue?) {
        clearTrial(issue)
        reconcile()
        onStateChange?()
        if panelOpen { measure() }
    }

    func setAtLogin(_ value: Bool) {
        let service = SMAppService.mainApp
        loginError = false
        do {
            if value {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    try service.register()
                }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            loginError = true
            NSLog("Always 120Hz for MacBook login item: %@", error.localizedDescription)
        }
        loginStatus = service.status
        if value == (loginStatus == .enabled) || loginStatus == .requiresApproval {
            loginError = false
        } else if value { loginError = true }
    }

    func stop() {
        for (center, token) in observers { center.removeObserver(token) }
        observers.removeAll()
        healthCheck?.invalidate()
        healthCheck = nil
        clearTrial(nil)
        cancelMeasurement()
        driver.stop()
    }
}
