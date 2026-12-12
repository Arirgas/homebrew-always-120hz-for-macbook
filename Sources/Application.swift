import AppKit
import SwiftUI

@main
@MainActor
final class Application: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = RefreshModel()
    private let popover = NSPopover()
    private var item: NSStatusItem!

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Application()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(showControls)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        item.button?.imagePosition = .imageLeading
        item.button?.imageScaling = .scaleProportionallyDown
        popover.behavior = .transient
        popover.delegate = self
        popover.animates = false
        model.onStateChange = { [weak self] in self?.updateStatus() }
        model.start()
        updateStatus()
        // Opt in once during a requested installation. Never re-enable a disabled login item on normal launches.
        if CommandLine.arguments.contains("--enable-login") {
            let before = model.loginStatus
            if before == .notRegistered || before == .notFound { model.setAtLogin(true) }
            print("Always 120Hz for MacBook login item enabled =", model.loginStatus == .enabled,
                  "approval required =", model.loginStatus == .requiresApproval,
                  "status", before.rawValue, "->", model.loginStatus.rawValue)
            fflush(stdout)
        }
    }

    private func updateStatus() {
        guard let button = item?.button else { return }
        let symbol = model.testing ? "timer" : model.limited ? "exclamationmark.triangle.fill" : model.enabled ? nil : "pause.fill"
        button.image = symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 10, weight: .medium)) }
        button.title = "120"
        button.toolTip = "Always 120Hz for MacBook · " + model.summary
        button.setAccessibilityLabel("Always 120Hz for MacBook, " + model.summary)
    }

    @objc private func showControls() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else if popover.isShown {
            hide()
        } else {
            show()
        }
    }

    private func show() {
        guard let anchor = item.button else { return }
        if model.testing { model.openComparison() } else { model.panelDidOpen() }
        let root = MenuPanel(model: model, close: { [weak self] in self?.hide() },
                             openDisplays: { [weak self] in self?.displays() })
        let host = NSHostingController(rootView: root)
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.contentSize = host.view.fittingSize
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        if let window = host.view.window {
            window.makeKey()
        }
    }

    private func hide() {
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        model.panelDidClose()
        popover.contentViewController = nil
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popover.isShown { show() }
        return true
    }

    private func showMenu() {
        hide()
        guard let button = item.button else { return }
        let menu = NSMenu()
        let title = NSMenuItem(title: "Always 120Hz for MacBook · " + model.summary, action: nil, keyEquivalent: "")
        menu.addItem(title)
        menu.addItem(.separator())
        func command(_ label: String, _ selector: Selector, _ key: String = "") {
            let item = menu.addItem(withTitle: label, action: selector, keyEquivalent: key)
            item.target = self
        }
        let t = model.t
        if model.testing {
            command(t("Cancel power test", "Отменить тест расхода"), #selector(cancelTrial))
        } else {
            command(model.enabled ? t("Pause", "Приостановить") : t("Keep 120 Hz", "Удерживать 120 Гц"), #selector(toggle))
        }
        command(t("Display settings…", "Настройки дисплея…"), #selector(displays))
        menu.addItem(.separator())
        command(t("Quit Always 120Hz for MacBook", "Выйти из Always 120Hz for MacBook"), #selector(quit), "q")
        item.menu = menu
        button.performClick(nil)
        item.menu = nil
    }

    @objc private func cancelTrial() { model.cancelTrial() }

    @objc private func toggle() { model.setEnabled(!model.enabled) }

    @objc private func displays() {
        hide()
        if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") {
            if !NSWorkspace.shared.open(url) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
            }
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
        NSStatusBar.system.removeStatusItem(item)
    }
}
