import Foundation

struct DailyPlan: Codable, Equatable {
    let start: DateComponents
    let originals: [String]
    let personal: [String]
    let slots: [Bool]

    init<R: RandomNumberGenerator>(start: DateComponents, originals: [String], personal: [String],
                                   percent: Int, keeping current: String?, random: inout R) {
        self.start = start
        func deck(_ ids: [String]) -> [String] {
            var result = ids.shuffled(using: &random)
            if let current, let index = result.firstIndex(of: current) {
                result.swapAt(0, index)
            }
            return result
        }
        self.originals = deck(originals)
        self.personal = deck(personal)
        let count = originals.isEmpty ? 4 : personal.isEmpty ? 0 : percent / 25
        var mix = (0..<4).map { $0 < count }.shuffled(using: &random)
        if let current, let index = mix.firstIndex(of: personal.contains(current)) {
            mix.swapAt(0, index)
        }
        slots = mix
    }

    func id(on date: Date, calendar: Calendar) -> String? {
        guard let anchor = calendar.date(from: start),
              let days = calendar.dateComponents([.day], from: anchor, to: calendar.startOfDay(for: date)).day,
              !slots.isEmpty else { return nil }
        let offset = max(0, days)
        let slot = offset % slots.count
        let source = slots[slot]
        let pool = source ? personal : originals
        guard !pool.isEmpty else { return nil }
        let cycles = offset / slots.count
        let index = cycles * slots.filter { $0 == source }.count + slots.prefix(slot).filter { $0 == source }.count
        return pool[index % pool.count]
    }
}

struct WidgetQuote: Codable, Equatable {
    let text: String
    let signature: String?
}

struct QuoteSelection: Codable, Equatable {
    let day: DateComponents
    let id: String
}

struct WidgetSchedule: Codable, Equatable {
    static let kind = "YoursTrulyDaily"
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.local.yourstruly.ios")?
            .appending(path: "daily-v1.json")
    }

    let plan: DailyPlan
    let quotes: [String: WidgetQuote]
    var selection: QuoteSelection?

    func quote(on date: Date, calendar: Calendar) -> WidgetQuote? {
        if let selection, selection.day == calendar.dateComponents([.era, .year, .month, .day], from: date),
           let selected = quotes[selection.id] {
            return selected
        }
        return plan.id(on: date, calendar: calendar).flatMap { quotes[$0] }
    }
}
