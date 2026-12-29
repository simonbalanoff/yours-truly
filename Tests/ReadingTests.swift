import Metal
import XCTest
@testable import YoursTruly

final class ReadingTests: XCTestCase {
    func testRibbonPipeline() throws {
        guard let device = MTLCreateSystemDefaultDevice() else { throw XCTSkip("Metal unavailable") }
        _ = try RibbonShader.pipeline(device)
    }

    func testDailyRotationAndTopicChanges() throws {
        let quotes = try Quote.catalog()
        let expected = quotes.filter { $0.categories.contains("Motivation") }.map(\.id)
        XCTAssertGreaterThan(expected.count, 1)
        var reading = Reading(preferences: Preferences(categories: ["Motivation"]))
        var rng = SystemRandomNumberGenerator()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        func refresh(_ day: Int) -> String? {
            let date = Date(timeIntervalSince1970: Double(day * 86400))
            reading.refresh(quotes, at: date, calendar: calendar, random: &rng)
            return reading.daily
        }

        let picks = try expected.indices.map { try XCTUnwrap(refresh($0)) }
        XCTAssertEqual(picks.sorted(), expected.sorted())
        let lastDay = picks.count - 1
        XCTAssertEqual(refresh(lastDay), picks.last)
        reading.preferences.categories = []
        XCTAssertNil(refresh(lastDay))
        reading.preferences.categories = ["Confidence"]
        XCTAssertNotNil(refresh(lastDay))
    }

    func testImportAndFavoriteCleanup() throws {
        let lines = (1...365).map { "Fixture \($0)" }
        let input = lines + ["  FIXTURE   1 ", "", String(repeating: "a", count: 2001)]
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try input.joined(separator: "\r\n").write(to: url, atomically: true, encoding: .utf8)
        let pack = try QuotePack.read(url)
        XCTAssertNil(pack.signature)
        XCTAssertEqual(pack.lines, lines)
        XCTAssertEqual(pack.skipped, 2)

        var reading = Reading(preferences: Preferences(categories: ["Confidence"]))
        let quotes = try Quote.catalog()
        let original = reading.eligible(quotes)
        reading.install(pack)
        let id = try XCTUnwrap(reading.imported?.first?.id)
        XCTAssertTrue(reading.eligible(quotes).contains(id))
        reading.favorites.insert(id)
        reading.install(pack)
        XCTAssertTrue(reading.favorites.contains(id))
        reading.setMix(0)
        XCTAssertEqual(reading.eligible(quotes), original)
        reading.install(nil)
        XCTAssertFalse(reading.favorites.contains(id))
    }

    func testSignedMix() throws {
        let pack = try QuotePack("From: Alex\nEmoji: ❤️\n\nFirst\nSecond")
        XCTAssertEqual(pack.lines, ["First", "Second"])
        XCTAssertEqual(try QuotePack("From: Alex\nFirst").signature, "From Alex")
        XCTAssertEqual(try QuotePack("Emoji: 🫶🏽\nFirst").signature, "For you 🫶🏽")
        XCTAssertThrowsError(try QuotePack("Emoji: invalid\nFirst"))
        let quotes = try Quote.catalog()
        var reading = Reading(preferences: Preferences(categories: ["Confidence"]))
        var rng = SystemRandomNumberGenerator()
        for percent in [0, 25, 50, 75, 100] {
            reading.install(pack, percent: percent)
            XCTAssertEqual(reading.imported?.first?.label, "From Alex ❤️")
            let ids = Set(try XCTUnwrap(reading.imported).map(\.id))
            var hits = 0
            var dailyHits = 0
            for day in 0..<4 {
                let date = Date(timeIntervalSince1970: Double(day * 86400))
                reading.refresh(quotes, at: date, calendar: .current, random: &rng)
                if ids.contains(try XCTUnwrap(reading.daily)) { dailyHits += 1 }
                let pick = try XCTUnwrap(reading.draw(quotes, excluding: nil, random: &rng))
                if ids.contains(pick) { hits += 1 }
                reading = try JSONDecoder().decode(Reading.self, from: JSONEncoder().encode(reading))
            }
            XCTAssertEqual(dailyHits, percent / 25)
            XCTAssertEqual(hits, percent / 25)
        }
    }
}
