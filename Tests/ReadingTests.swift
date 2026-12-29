import XCTest
import Metal
@testable import YoursTruly

struct Seed: RandomNumberGenerator {
    var state: UInt64 = 9
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1
        return state
    }
}

final class ReadingTests: XCTestCase {
    var rng = Seed()
    var reading = Reading(preferences: Preferences(categories: ["Confidence"]))
    let date = Date(timeIntervalSince1970: 1700000000)
    let calendar = Calendar(identifier: .gregorian)

    func testRibbonPipeline() throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw XCTSkip("Metal unavailable") }
        _ = try RibbonShader.pipeline(device)
    }

    func testCatalogAndCycle() throws {
        let quotes = try Quote.catalog()
        XCTAssertEqual(quotes.count, 42)
        XCTAssertEqual(Set(quotes.map(\.id)).count, 42)
        let ids = reading.eligible(quotes)
        XCTAssertEqual(ids.count, 3)
        var seen = Set<String>()
        for _ in ids { seen.insert(try XCTUnwrap(reading.draw(ids, excluding: nil, random: &rng))) }
        XCTAssertEqual(seen, Set(ids))
        reading.preferences.categories = ["Motivation"]
        XCTAssertEqual(reading.eligible(quotes).count, 4)
    }

    func testRelaunchAndAllOff() throws {
        let quotes = try Quote.catalog()
        reading.refresh(quotes, at: date, calendar: calendar, random: &rng)
        let first = try XCTUnwrap(reading.daily)
        let file = LocalFile(folder: URL.temporaryDirectory.appending(path: UUID().uuidString))
        defer { try? FileManager.default.removeItem(at: file.folder) }
        try file.save(reading)
        reading = try XCTUnwrap(file.read())
        reading.refresh(quotes, at: date, calendar: calendar, random: &rng)
        XCTAssertEqual(reading.daily, first)
        reading.refresh(quotes, at: date.addingTimeInterval(86400), calendar: calendar, random: &rng)
        XCTAssertNotEqual(reading.daily, first)
        reading.preferences.categories = []
        reading.refresh(quotes, at: date, calendar: calendar, random: &rng)
        XCTAssertNil(reading.daily)
        reading.preferences.categories = ["Confidence"]
        reading.refresh(quotes, at: date, calendar: calendar, random: &rng)
        XCTAssertNotNil(reading.daily)
    }

    func testImport() throws {
        let catalog = try Quote.catalog()
        let lines = (1...365).map { "Fixture \($0)" } + ["  FIXTURE   1 ", "", String(repeating: "a", count: 2001)]
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString + ".txt")
        defer { try? FileManager.default.removeItem(at: url) }
        try lines.joined(separator: "\r\n").write(to: url, atomically: true, encoding: .utf8)
        let pack = try QuotePack.read(url)
        XCTAssertEqual(pack.lines.count, 365)
        XCTAssertEqual(pack.skipped, 2)
        reading.install(pack.lines)
        reading.refresh(catalog, at: date, calendar: calendar, random: &rng)
        let first = try XCTUnwrap(reading.daily)
        XCTAssertTrue(reading.imported?.contains { $0.id == first } == true)
        reading.favorites.insert(first)
        reading = try JSONDecoder().decode(Reading.self, from: JSONEncoder().encode(reading))
        reading.install(pack.lines)
        XCTAssertTrue(reading.favorites.contains(first))
        reading.showImported = false
        XCTAssertFalse(reading.eligible(catalog).contains(first))
        reading.install([])
        XCTAssertNil(reading.imported)
        XCTAssertFalse(reading.favorites.contains(first))
    }
}
