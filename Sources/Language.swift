import Foundation

enum Language: String, CaseIterable {
    case system, english = "en", russian = "ru"

    func resolved(_ preferences: [String] = Locale.preferredLanguages) -> Language {
        if self != .system { return self }
        for tag in preferences {
            switch tag.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first {
            case "ru": return .russian
            case "en": return .english
            default: continue
            }
        }
        return .english
    }
}

/// Keep each pair together so the compiler requires a translation in both languages.
struct Strings {
    let russian: Bool
    init(_ choice: Language) { russian = choice.resolved() == .russian }
    var locale: Locale { Locale(identifier: russian ? "ru_RU" : "en_US") }
    func callAsFunction(_ english: String, _ russianText: String) -> String {
        russian ? russianText : english
    }
    func languageName(_ language: Language) -> String {
        switch language {
        case .system: return self("System", "Системный")
        case .english: return "English"
        case .russian: return "Русский"
        }
    }
    func number(_ number: Double, signed: Bool = false) -> String {
        let value = abs(number) < 0.05 ? 0 : number
        let sign = signed && value > 0 ? "+" : ""
        return sign + String(format: "%.1f", locale: locale, value)
    }
    func watts(_ number: Double, signed: Bool = false) -> String {
        self.number(number, signed: signed) + self(" W", " Вт")
    }
    func elapsed(_ seconds: Double) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
    func source(_ source: PowerSource) -> String {
        source == .battery ? self("Battery discharge", "Разряд батареи") : self("Mac power on AC", "Питание от сети")
    }
    func issue(_ issue: PowerIssue) -> String {
        switch issue {
        case .unavailable: return self("Power counters are unavailable on this Mac.", "Счётчики питания на этом Mac недоступны.")
        case .powerChanged: return self("Power source changed. Start another test.", "Источник питания изменился. Повторите тест.")
        case .stale: return self("Power readings stalled or reset. Try again.", "Счётчики не обновились или сбросились. Повторите тест.")
        case .interrupted: return self("The display or power mode changed. Test stopped.", "Экран или режим питания изменился. Тест остановлен.")
        case .cancelled: return self("Test cancelled. Your setting is restored.", "Тест отменён. Исходный режим восстановлен.")
        }
    }
}
