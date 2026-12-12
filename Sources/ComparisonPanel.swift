import SwiftUI

struct ComparisonPanel: View {
    @ObservedObject var model: RefreshModel
    private var t: Strings { model.t }
    private var source: PowerSource? { model.trial?.source ?? model.availableSource }
    private var testInfo: String {
        if model.lowPower { return t("Turn off Low Power Mode before testing.", "Перед тестом выключите энергосбережение.") }
        if !model.canCompare { return t("Select ProMotion on your MacBook to compare.", "Для сравнения выберите ProMotion на MacBook.") }
        if let report = model.result, let source, source != report.source {
            if source == .battery {
                return t("The saved test ran on AC. The next test will measure battery discharge if you stay unplugged.",
                         "Прошлый тест выполнен от сети. Чтобы измерить разряд батареи в следующем тесте, оставьте зарядку отключённой.")
            }
            return t("The saved test ran on battery. On AC, the next test will measure Mac power excluding charging.",
                     "Прошлый тест выполнен на батарее. При питании от сети следующий замер покажет расход Mac без учёта зарядки.")
        }
        if source == .adapter {
            return t("On AC, this measures the Mac’s power use excluding charging. Unplug before starting to measure battery drain.",
                     "При питании от сети замер исключает зарядку батареи. Чтобы измерить разряд, отключите адаптер до старта.")
        }
        if source == .battery {
            return t("This measures battery discharge for the entire Mac. Keep the charger disconnected until the test ends.",
                     "Измеряем разряд батареи всего Mac. Не подключайте зарядку до конца теста.")
        }
        return t.issue(.unavailable)
    }

    private func text(_ value: String) -> some View {
        Text(value).font(.system(size: 12)).foregroundStyle(.secondary).lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stageCard(_ trial: PowerTrial) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(t.source(trial.source))
                Spacer()
                Text(t.elapsed(trial.elapsed)).monospacedDigit()
            }.font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.8))
            Text(trial.stage == 0 ? t("Waiting for data", "Ожидаем данные") :
                    t("Interval \(trial.stage) of 4", "Интервал \(trial.stage) из 4"))
                .font(.system(size: 23, weight: .semibold, design: .rounded))
            HStack(spacing: 5) {
                ForEach(1...4, id: \.self) { i in
                    Capsule().fill(i < trial.stage ? mint : i == trial.stage ? mint.opacity(0.55) : .white.opacity(0.17))
                        .frame(height: 7)
                }
            }.accessibilityHidden(true)
            Text(trial.pixelEnabled ? t("On · requesting 120 Hz", "Вкл. · запрос 120 Гц")
                 : t("Off · normal ProMotion", "Выкл. · обычный ProMotion"))
                .font(.system(size: 12, weight: .medium))
        }.meterCard()
    }

    private func row(_ label: String, _ power: Double, peak: Double, color: Color) -> some View {
        HStack(spacing: 8) {
            Text(label).frame(width: 60, alignment: .leading)
            GeometryReader { geo in
                Capsule().fill(.white.opacity(0.12)).overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: max(2, geo.size.width * power / peak))
                }
            }.frame(height: 8)
            Text(t.watts(power)).monospacedDigit().frame(minWidth: 68, alignment: .trailing)
        }.font(.system(size: 13, weight: .medium)).accessibilityElement(children: .combine)
    }

    private func resultCard(_ report: PowerResult) -> some View {
        let peak = max(report.onWatts, report.offWatts)
        return VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(t.source(report.source))
                Spacer()
                Text(report.date.formatted(.dateTime.locale(t.locale).day().month(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute()))
            }.font(.system(size: 12)).foregroundStyle(.white.opacity(0.8))
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text(t.watts(report.difference, signed: true))
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                Text(t.number(report.percent, signed: true) + "%").foregroundStyle(mint)
                    .font(.system(size: 15, weight: .medium))
            }.lineLimit(1).minimumScaleFactor(0.75)
            row(t("Off", "Выкл."), report.offWatts, peak: peak, color: .white.opacity(0.72))
            row(t("On", "Вкл."), report.onWatts, peak: peak, color: mint)
            Text(t("On minus off · ", "Вкл. минус выкл. · ") + t.elapsed(report.duration))
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.75))
        }.meterCard()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(t("Compare power use", "Сравнение расхода"), systemImage: "bolt.batteryblock")
                .font(.system(size: 15, weight: .semibold))
            if let trial = model.trial {
                stageCard(trial)
                text(t("You can close the menu. Keep the brightness and workload steady. The app restores your setting automatically.",
                       "Меню можно закрыть. Сохраняйте яркость и нагрузку. После теста приложение вернёт исходный режим."))
                Button(t("Cancel test", "Отменить тест"), action: model.cancelTrial)
                    .controlSize(.large).frame(maxWidth: .infinity)
            } else {
                if let issue = model.powerIssue {
                    text(t.issue(issue))
                }
                if let result = model.result {
                    resultCard(result)
                    text(result.noisy
                         ? t("The difference is small or the readings varied. Repeat under a steady workload.",
                             "Разница мала или показания нестабильны. Повторите тест при постоянной нагрузке.")
                         : t("Whole-Mac averages. Other apps can affect this difference.",
                             "Средние значения для всего Mac. На разницу могут влиять другие приложения."))
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(t("About 4–6 minutes", "Около 4–6 минут")).font(.system(size: 21, weight: .semibold, design: .rounded))
                        Text(t("Two intervals with the animation on and two with it off. We’ll compare the average watts in each mode.",
                               "Два интервала с анимацией и два без неё. Сравним среднюю мощность в ваттах."))
                            .font(.system(size: 13)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading).meterCard()
                    text(t("Keep brightness and workload steady. The original setting returns automatically.",
                           "Оставьте яркость и нагрузку постоянными. Исходный режим восстановится автоматически."))
                }
                text(testInfo)
                HStack {
                    if model.result != nil {
                        Button(t("Clear", "Очистить"), action: model.forgetResult).buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(model.result == nil ? t("Start test", "Начать тест") : t("Test again", "Повторить тест"),
                           action: model.beginTrial)
                        .controlSize(.large).buttonStyle(.borderedProminent).tint(sea).disabled(!model.canCompare)
                }
            }
        }
    }
}
