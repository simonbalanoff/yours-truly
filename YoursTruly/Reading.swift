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

struct QuotePack {
    let lines: [String]
    let skipped: Int
    let signature: String?

    enum HeaderError: LocalizedError {
        case name, emoji

        var errorDescription: String? {
            switch self {
            case .name: return "Use one From line with a name of up to 60 characters."
            case .emoji: return "Use one Emoji line with a single emoji, or leave that line out."
            }
        }
    }

    init(_ text: String) throws {
        var sender: String?
        var emoji: String?
        var inHeader = true
        var result: [String] = []
        var rejected = 0
        var seen = Set<String>()
        for line in text.split(whereSeparator: \.isNewline) {
            let value = line.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
            guard !value.isEmpty else { continue }
            if inHeader, let colon = value.firstIndex(of: ":") {
                let field = value[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let content = value[value.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                switch field {
                case "from":
                    guard sender == nil, content.utf8.count <= 512, (1...60).contains(content.count),
                          !content.unicodeScalars.contains(where: { $0.properties.isBidiControl || $0.properties.generalCategory == .control }) else {
                        throw HeaderError.name
                    }
                    sender = content
                    continue
                case "emoji":
                    guard emoji == nil, content.utf8.count <= 64, content.count == 1, let first = content.unicodeScalars.first,
                          first.properties.isEmoji, first.properties.isEmojiPresentation || content.unicodeScalars.count > 1 || first.value > 127 else {
                        throw HeaderError.emoji
                    }
                    emoji = content
                    continue
                default: break
                }
            }
            inHeader = false
            let key = value.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
            guard value.count <= 2000, seen.insert(key).inserted else {
                rejected += 1
                continue
            }
            result.append(value)
        }
        lines = result
        skipped = rejected
        signature = sender == nil && emoji == nil ? nil :
            [sender.map { "From \($0)" } ?? "For you", emoji].compactMap { $0 }.joined(separator: " ")
    }

    static func read(_ url: URL) throws -> QuotePack {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let data = try handle.read(upToCount: 4_000_001), data.count <= 4_000_000,
              let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        let pack = try QuotePack(text)
        guard !pack.lines.isEmpty, pack.lines.count <= 5000 else { throw CocoaError(.fileReadCorruptFile) }
        return pack
    }
}

struct Entry: Identifiable, Codable {
    let id: String
    let text: String
    let label: String
}

struct Preferences: Codable, Equatable {
    var categories: Set<String>
    var theme = "Indigo"
    func allows(_ quote: Quote) -> Bool {
        !categories.isDisjoint(with: quote.categories)
    }
}

struct Reading: Codable {
    var preferences: Preferences
    var imported: [Entry]?
    private var showImported: Bool?
    private var importPercent: Int?
    private var plan: DailyPlan?
    private var browseSlots: [Bool]?
    var favorites: Set<String> = []
    var daily: String?
    var selection: QuoteSelection?
    var displayedID: String? { selection?.id ?? daily }
    var day = DateComponents()
    var used: Set<String> = []

    init(preferences: Preferences) {
        self.preferences = preferences
    }

    var percentage: Int {
        guard imported?.isEmpty == false else { return 0 }
        return importPercent ?? (showImported == true ? 100 : 0)
    }

    var usingImport: Bool { percentage > 0 }

    mutating func setMix(_ percent: Int) {
        importPercent = percent
        showImported = percent > 0
        plan = nil
        browseSlots = nil
    }

    func entries(_ catalog: [Quote]) -> [Entry] {
        catalog.map { Entry(id: $0.id, text: $0.text, label: $0.primaryCategory) } + (imported ?? [])
    }

    func eligible(_ catalog: [Quote]) -> [String] {
        let builtIn = percentage == 100 ? [] : catalog.filter(preferences.allows).map(\.id)
        return builtIn + (usingImport ? imported?.map(\.id) ?? [] : [])
    }

    mutating func install(_ pack: QuotePack?, percent: Int = 100) {
        let old = imported ?? []
        let lookup = Dictionary(uniqueKeysWithValues: old.map { ($0.text, $0.id) })
        let replacements = (pack?.lines ?? []).map { text in
            Entry(id: lookup[text] ?? UUID().uuidString, text: text, label: pack?.signature ?? "For you")
        }
        let removed = Set(old.map(\.id)).subtracting(replacements.map(\.id))
        favorites.subtract(removed)
        used.subtract(removed)
        imported = replacements.isEmpty ? nil : replacements
        setMix(replacements.isEmpty ? 0 : percent)
    }

    mutating func refresh<R: RandomNumberGenerator>(_ catalog: [Quote], at date: Date, calendar: Calendar, random: inout R) {
        let today = calendar.dateComponents([.era, .year, .month, .day], from: date)
        let originals = percentage == 100 ? [] : catalog.filter(preferences.allows).map(\.id)
        let personal = usingImport ? imported?.map(\.id) ?? [] : []
        if plan == nil || Set(plan?.originals ?? []) != Set(originals) || Set(plan?.personal ?? []) != Set(personal) {
            plan = DailyPlan(start: today, originals: originals, personal: personal, percent: percentage,
                             keeping: day == today ? daily : nil, random: &random)
        }
        if let selection, selection.day != today || !(originals.contains(selection.id) || personal.contains(selection.id)) {
            self.selection = nil
        }
        day = today
        daily = plan?.id(on: date, calendar: calendar)
        if let daily { used.insert(daily) }
    }

    func widgetSchedule(_ catalog: [Quote]) -> WidgetSchedule? {
        guard let plan else { return nil }
        let ids = Set(plan.originals + plan.personal)
        let personal = Set(plan.personal)
        var quotes: [String: WidgetQuote] = [:]
        for entry in entries(catalog) where ids.contains(entry.id) {
            let signed = personal.contains(entry.id) && entry.label != "For you"
            quotes[entry.id] = WidgetQuote(text: String(entry.text.prefix(180)), signature: signed ? entry.label : nil)
        }
        return WidgetSchedule(plan: plan, quotes: quotes, selection: selection)
    }

    mutating func draw<R: RandomNumberGenerator>(_ catalog: [Quote], excluding current: String?, random: inout R) -> String? {
        let builtIn = percentage == 100 ? [] : catalog.filter(preferences.allows).map(\.id)
        let personal = usingImport ? imported?.map(\.id) ?? [] : []
        guard !builtIn.isEmpty || !personal.isEmpty else { return nil }

        var useImport = builtIn.isEmpty
        if !builtIn.isEmpty && !personal.isEmpty {
            var slots = browseSlots ?? []
            if slots.isEmpty {
                slots = (0..<4).map { $0 * 25 < percentage }.shuffled(using: &random)
            }
            useImport = slots.removeLast()
            browseSlots = slots
        }
        let pool = useImport ? personal : builtIn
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
