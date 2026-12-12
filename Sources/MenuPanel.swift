import AppKit
import SwiftUI
import ServiceManagement

let sea = Color(red: 0.03, green: 0.57, blue: 0.53)
let mint = Color(red: 0.49, green: 0.97, blue: 0.83)

private struct Meter: View {
    private var t: Strings { model.t }
    @ObservedObject var model: RefreshModel
    private var valid: FrameSample? {
        guard let sample = model.sample, sample.reliable else { return nil }
        return sample
    }
    private var color: Color { model.limited ? .orange : model.enabled ? mint : Color(red: 0.63, green: 0.8, blue: 1) }
    private var caption: String {
        if !model.canMeasure { return t("Measurement unavailable", "Замер недоступен") }
        if model.measuring { return t("Measuring framebuffer updates…", "Идёт замер кадрового буфера…") }
        if model.sample != nil && valid == nil { return t("No reliable reading. Try again.", "Не удалось измерить. Повторите замер.") }
        return t("Framebuffer · 3 s average", "Кадровый буфер · среднее за 3 с")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                Image(systemName: "laptopcomputer").font(.system(size: 13, weight: .medium))
                Text(t("Built-in display", "Встроенный дисплей")).font(.system(size: 13, weight: .medium))
            }.foregroundStyle(.white.opacity(0.82))
            HStack(alignment: .center, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(valid.map { String(Int($0.frequency.rounded())) } ?? "—")
                        .font(.system(size: 46, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.identity)
                    Text(t("Hz", "Гц")).font(.system(size: 20, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                }.accessibilityElement(children: .combine)
                Spacer(minLength: 4)
                Button(action: model.measure) {
                    Label(model.measuring ? t("Reading…", "Замер…") : t("Measure", "Измерить"), systemImage: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12).frame(height: 29)
                        .background(Capsule().fill(.white.opacity(0.12)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .disabled(model.measuring || !model.canMeasure)
                .help(t("Measure framebuffer updates for three seconds", "Измерить среднюю частоту обновления кадрового буфера за три секунды"))
            }.frame(height: 65)
            GeometryReader { geo in
                let segments = 40
                let gap: CGFloat = 2.5
                let width = (geo.size.width - gap * CGFloat(segments - 1)) / CGFloat(segments)
                let filled = Int((min(valid?.frequency ?? 0, 120) / 120 * Double(segments)).rounded())
                HStack(spacing: gap) {
                    ForEach(0..<segments, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(i < filled ? color.opacity(0.58 + Double(i) / 95) : .white.opacity(0.13))
                            .frame(width: max(1, width))
                    }
                }
            }.frame(height: 12).padding(.bottom, 12).accessibilityHidden(true)
            HStack(spacing: 3) {
                Text(caption)
                Spacer(minLength: 0)
                if let valid, !model.measuring {
                    Text(valid.capturedAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().second()))
                        .monospacedDigit()
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(.white.opacity(0.75))
        }
        .meterCard()
    }
}

extension View {
    func meterCard() -> some View {
        self
        .padding(16)
        .foregroundStyle(Color.white)
        .background(
            LinearGradient(colors: [Color(red: 0.066, green: 0.128, blue: 0.2),
                                    Color(red: 0.07, green: 0.218, blue: 0.26)],
                           startPoint: .bottomLeading, endPoint: .topTrailing),
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
        .accessibilityElement(children: .contain)
    }
}

enum PanelPage { case main, help, comparison }

struct MenuPanel: View {
    @ObservedObject var model: RefreshModel
    let close: () -> Void
    let openDisplays: () -> Void
    @State private var page: PanelPage
    private var t: Strings { model.t }

    init(model: RefreshModel, close: @escaping () -> Void, openDisplays: @escaping () -> Void, page: PanelPage? = nil) {
        self.model = model
        self.close = close
        self.openDisplays = openDisplays
        _page = State(initialValue: page ?? (model.testing ? .comparison : .main))
    }

    private func navigate(_ next: PanelPage) {
        page = next
        switch next {
        case .help: model.panelDidClose()
        case .main: model.panelDidOpen()
        case .comparison: model.openComparison()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 46, height: 46).padding(.leading, -4)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Always 120Hz for MacBook").font(.system(size: 15, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.82)
                HStack(spacing: 6) {
                    Circle().fill(model.limited ? Color.orange : model.pixelRequested ? sea : .secondary)
                        .frame(width: 7, height: 7)
                    Text(model.summary).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            Toggle(t("Keep 120 Hz", "Удерживать 120 Гц"), isOn: Binding(get: { model.pixelRequested }, set: model.setEnabled))
                .toggleStyle(.switch).labelsHidden().tint(sea).disabled(model.testing)
                .help(t("Request 120 Hz on the built-in display", "Удерживать 120 Гц на встроенном дисплее"))
        }
    }

    private func rowIcon(_ symbol: String) -> some View {
        Image(systemName: symbol).frame(width: 19).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    private func menuRow(_ label: String, icon: String, arrow: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                rowIcon(icon)
                Text(label)
                Spacer()
                Image(systemName: arrow).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    .frame(width: 29)
            }.frame(height: 34).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private var preferences: some View {
        VStack(alignment: .leading, spacing: 0) {
            menuRow(t("Compare power use", "Сравнить расход энергии"), icon: "bolt.batteryblock", arrow: "chevron.right") {
                navigate(.comparison)
            }
            HStack(spacing: 9) {
                rowIcon("globe")
                Text(t("Language", "Язык")).accessibilityHidden(true)
                Spacer()
                Picker(t("Language", "Язык"), selection: Binding(get: { model.language }, set: model.setLanguage)) {
                    ForEach(Language.allCases, id: \.self) { option in
                        Text(t.languageName(option)).tag(option)
                    }
                }.labelsHidden().pickerStyle(.menu).controlSize(.small).fixedSize()
            }.frame(height: 34)
            HStack(spacing: 9) {
                rowIcon("power")
                Text(t("Launch at login", "Запускать при входе")).accessibilityHidden(true)
                Spacer()
                Toggle(t("Launch at login", "Запускать при входе"), isOn: Binding(
                    get: { model.loginStatus == .enabled }, set: model.setAtLogin))
                    .labelsHidden().toggleStyle(.switch).tint(sea).controlSize(.small)
                    .help(t("Start the app in the background when you sign in", "Запускать приложение в фоне при входе в macOS"))
            }.frame(height: 34)
            if model.loginStatus == .requiresApproval || model.loginError {
                Button {
                    close()
                    SMAppService.openSystemSettingsLoginItems()
                } label: {
                    Text(t("Check login items in System Settings.", "Проверьте объекты входа в настройках macOS."))
                        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                }.buttonStyle(.link).padding(.vertical, 3)
            }
            menuRow(t("Display settings", "Настройки дисплея"), icon: "display", arrow: "arrow.up.right", action: openDisplays)
        }.padding(.horizontal, 3)
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("How it works", "Как это работает")).font(.headline)
            Text(t("One faint pixel near the bottom edge changes color. Core Animation requests 120 Hz. macOS decides the actual rate.",
                   "Один почти прозрачный пиксель у нижнего края экрана меняет цвет. Core Animation запрашивает 120 Гц. Частоту выбирает macOS."))
            Text(t("The meter counts framebuffer updates. Games and videos may render fewer frames. Toggle the animation to compare readings.",
                   "Замер показывает частоту обновления кадрового буфера. В играх и видео она может быть ниже. Для сравнения выключите анимацию."))
            Text(t("Compare power use runs four intervals and saves only the latest result on this Mac. In the results, Clear deletes it.",
                   "Тест расхода энергии занимает четыре интервала. На Mac сохраняется только последний результат. Его можно удалить кнопкой «Очистить»."))
            Label(t("Continuous animation can shorten battery life.", "Постоянная анимация может ускорить разряд батареи."), systemImage: "battery.50")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
        }.font(.system(size: 13)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 3)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            switch page {
            case .help: instructions
            case .comparison: ComparisonPanel(model: model)
            case .main:
                Meter(model: model)
                if let hint = model.hint {
                    Label(hint, systemImage: "info.circle")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 3)
                }
                preferences
            }
            Divider()
            HStack {
                Button {
                    if model.testing { close() } else { navigate(page == .main ? .help : .main) }
                } label: {
                    if model.testing {
                        Label(t("Run in background", "Оставить в фоне"), systemImage: "chevron.down")
                    } else if page != .main {
                        Label(t("Back", "Назад"), systemImage: "chevron.left")
                    } else {
                        Label(t("How it works", "Как это работает"), systemImage: "questionmark.circle")
                    }
                }.buttonStyle(.plain)
                Spacer()
                Button { NSApp.terminate(nil) } label: {
                    HStack(spacing: 6) {
                        Text(t("Quit", "Выйти"))
                        Text("⌘Q").foregroundStyle(.tertiary)
                    }
                }.keyboardShortcut("q").buttonStyle(.plain)
            }.font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                .padding(.horizontal, 3)
        }.padding(16).frame(width: 356)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.locale, t.locale)
        .environment(\.appearsActive, true)
        .onExitCommand(perform: close)
    }
}
