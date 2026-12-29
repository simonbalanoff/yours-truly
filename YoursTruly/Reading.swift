import Foundation

struct Quote: Decodable, Identifiable {
    let id: String
    let text: String
    let primaryCategory: String
    let categories: [String]
    let tone: String
    let timeOfDay: [String]
    let author: String?

    static func catalog() throws -> [Quote] {
        let url = Bundle.main.url(forResource: "Quotes-v1", withExtension: "json")
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode([Quote].self, from: Data(contentsOf: url))
    }
}

struct Entry: Identifiable, Codable {
    let id: String
    let text: String
    let label: String
}

struct Preferences: Codable, Equatable {
    var categories: Set<String>
    var theme = "Rose"
    func allows(_ quote: Quote) -> Bool {
        !categories.isDisjoint(with: quote.categories)
    }
}

struct Reading: Codable {
    var preferences: Preferences
    var imported: [Entry]?
    var showImported: Bool?
    var favorites: Set<String> = []
    var daily: String?
    var day = DateComponents()
    var used: Set<String> = []
    var usingImport: Bool {
        showImported == true && imported?.isEmpty == false
    }

    func entries(_ catalog: [Quote]) -> [Entry] {
        catalog.map { Entry(id: $0.id, text: $0.text, label: $0.primaryCategory) } + (imported ?? [])
    }

    func eligible(_ catalog: [Quote]) -> [String] {
        if usingImport, let imported { return imported.map(\.id) }
        return catalog.filter(preferences.allows).map(\.id)
    }

    mutating func install(_ lines: [String]) {
        let old = imported ?? []
        let lookup = Dictionary(uniqueKeysWithValues: old.map { ($0.text, $0) })
        let replacements = lines.map { lookup[$0] ?? Entry(id: UUID().uuidString, text: $0, label: "For you") }
        let removed = Set(old.map(\.id)).subtracting(replacements.map(\.id))
        favorites.subtract(removed)
        used.subtract(removed)
        imported = replacements.isEmpty ? nil : replacements
        showImported = !replacements.isEmpty
    }

    mutating func refresh<R: RandomNumberGenerator>(_ catalog: [Quote], at date: Date, calendar: Calendar, random: inout R) {
        let today = calendar.dateComponents([.era, .year, .month, .day], from: date)
        let ids = eligible(catalog)
        if day == today, let daily, ids.contains(daily) { return }
        day = today
        daily = draw(ids, excluding: daily, random: &random)
    }

    mutating func draw<R: RandomNumberGenerator>(_ ids: [String], excluding current: String?, random: inout R) -> String? {
        guard !ids.isEmpty else { return nil }
        let pool = ids
        var choices = pool.filter { !used.contains($0) }
        if choices.isEmpty {
            used.subtract(pool)
            choices = pool.count > 1 ? pool.filter { $0 != current } : pool
        }
        guard let id = choices.randomElement(using: &random) else { return nil }
        used.insert(id)
        return id
    }
}
