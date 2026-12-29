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
        guard trail.indices.contains(index) else { return nil }
        return entries.first { $0.id == trail[index] }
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
        if day != reading.day { update { _ in } }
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
        publishWidget()
        if reset {
            trail = [next.daily].compactMap { $0 }
            index = 0
        }
        return true
    }

    private func publishWidget() {
        guard ProcessInfo.processInfo.environment["YT_TEST_STORE"] == nil,
              let schedule = reading.widgetSchedule(catalog), schedule != publishedSchedule,
              var url = WidgetSchedule.file else { return }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let data = try encoder.encode(schedule)
            if (try? Data(contentsOf: url)) != data {
                try data.write(to: url, options: [.atomic, .completeFileProtection])
                var attributes = URLResourceValues()
                attributes.isExcludedFromBackup = true
                try url.setResourceValues(attributes)
                WidgetCenter.shared.reloadTimelines(ofKind: WidgetSchedule.kind)
            }
            publishedSchedule = schedule
        } catch {
            try? FileManager.default.removeItem(at: url)
            publishedSchedule = nil
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSchedule.kind)
        }
    }

    private func commit(_ next: Reading) -> Bool {
        do {
            try repository.save(next)
            reading = next
            return true
        } catch {
            saveError = true
            return false
        }
    }

    func move(_ step: Int) {
        if trail.indices.contains(index + step) {
            index += step
        } else if step == 1 {
            var next = reading
            guard let id = next.draw(catalog, excluding: current?.id, random: &random),
                  commit(next) else { return }
            trail.append(id)
            index += 1
        }
    }

    func binding<T>(_ key: WritableKeyPath<Preferences, T>) -> Binding<T> {
        Binding(get: { self.reading.preferences[keyPath: key] }, set: { value in
            self.update { $0.preferences[keyPath: key] = value }
        })
    }
}
