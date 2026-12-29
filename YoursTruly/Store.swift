import SwiftUI
import WidgetKit

protocol Repository {
    func read() throws -> Reading?
    func save(_ value: Reading) throws
}

struct LocalFile: Repository {
    let folder: URL

    static var defaultFolder: URL {
        #if DEBUG
        if let name = ProcessInfo.processInfo.environment["YT_TEST_STORE"], let id = UUID(uuidString: name) {
            return URL.temporaryDirectory.appending(path: id.uuidString)
        }
        #endif
        return URL.applicationSupportDirectory.appending(path: "Private")
    }

    init(folder: URL = LocalFile.defaultFolder) {
        self.folder = folder
    }

    var url: URL { folder.appending(path: "reading-v2.json") }

    func read() throws -> Reading? {
        do {
            return try JSONDecoder().decode(Reading.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            let legacy = folder.appending(path: "reading-v1.json")
            guard FileManager.default.fileExists(atPath: legacy.path) else { return nil }
            return try JSONDecoder().decode(Reading.self, from: Data(contentsOf: legacy))
        }
    }

    func save(_ value: Reading) throws {
        var directory = folder
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        try JSONEncoder().encode(value).write(to: url, options: [.atomic, .completeFileProtection])
    }
}

@MainActor
final class Store: ObservableObject {
    @Published private(set) var reading = Reading(preferences: Preferences(categories: []))
    @Published var failed = false
    @Published var saveError = false
    @Published private(set) var trail: [String] = []
    @Published private(set) var index = 0
    private(set) var catalog: [Quote] = []
    private let repository: Repository
    private let now: () -> Date
    private var publishedSchedule: WidgetSchedule?
    private var random = SystemRandomNumberGenerator()
    var categories: [String] { Set(catalog.map(\.primaryCategory)).sorted() }
    var entries: [Entry] { reading.entries(catalog) }
    var current: Entry? {
        guard let id = reading.displayedID else { return nil }
        return entries.first { $0.id == id }
    }

    init(repository: Repository = LocalFile(), now: @escaping () -> Date = Date.init) {
        self.repository = repository
        self.now = now
        load()
    }

    func load() {
        do {
            catalog = try Quote.catalog()
            reading = try repository.read() ?? Reading(preferences: Preferences(categories: Set(categories)))
            failed = false
            update { _ in }
        } catch {
            failed = true
        }
    }

    func refreshDay() {
        let day = Calendar.current.dateComponents([.era, .year, .month, .day], from: now())
        if day != reading.day {
            update { _ in }
        } else if publishedSchedule == nil {
            publishWidget(reading.widgetSchedule(catalog))
        }
    }

    @discardableResult
    func update(_ edit: (inout Reading) -> Void) -> Bool {
        guard !failed else { return false }
        var next = reading
        edit(&next)
        next.refresh(catalog, at: now(), calendar: .current, random: &random)
        let reset = next.day != reading.day || next.daily != reading.daily || trail.isEmpty ||
            next.eligible(catalog) != reading.eligible(catalog)
        guard commit(next) else { return false }
        if reset {
            trail = [next.daily].compactMap { $0 }
            if let selection = next.selection, selection.id != next.daily {
                trail.append(selection.id)
            }
            index = max(0, trail.count - 1)
        }
        return true
    }

    private func publishWidget(_ schedule: WidgetSchedule?) {
        guard ProcessInfo.processInfo.environment["YT_TEST_STORE"] == nil,
              var schedule, var url = WidgetSchedule.file else { return }
        schedule.selection = reading.displayedID.map { QuoteSelection(day: reading.day, id: $0) }
        guard schedule != publishedSchedule else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let data = try encoder.encode(schedule)
            if publishedSchedule != nil || (try? Data(contentsOf: url)) != data {
                try data.write(to: url, options: [.atomic, .completeFileProtection])
                var attributes = URLResourceValues()
                attributes.isExcludedFromBackup = true
                try url.setResourceValues(attributes)
            }
            publishedSchedule = schedule
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSchedule.kind)
        } catch {
            try? FileManager.default.removeItem(at: url)
            publishedSchedule = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSchedule.kind)
        }
    }

    private func commit(_ next: Reading, browsing: Bool = false) -> Bool {
        do {
            try repository.save(next)
            reading = next
            let cached = browsing ? publishedSchedule : nil
            publishWidget(cached ?? next.widgetSchedule(catalog))
            return true
        } catch {
            saveError = true
            return false
        }
    }

    func move(_ step: Int) {
        refreshDay()
        let destination = index + step
        var next = reading
        let id: String
        if trail.indices.contains(destination) {
            id = trail[destination]
        } else if step == 1, let drawn = next.draw(catalog, excluding: current?.id, random: &random) {
            id = drawn
        } else {
            return
        }
        next.selection = id == next.daily ? nil : QuoteSelection(day: next.day, id: id)
        guard commit(next, browsing: true) else { return }
        if destination == trail.count { trail.append(id) }
        index = destination
    }

    func binding<T>(_ key: WritableKeyPath<Preferences, T>) -> Binding<T> {
        Binding(get: { self.reading.preferences[keyPath: key] }, set: { value in
            self.update { $0.preferences[keyPath: key] = value }
        })
    }
}
