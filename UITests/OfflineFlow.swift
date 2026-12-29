import XCTest

final class OfflineFlow: XCTestCase {
    @MainActor
    func testDailyReading() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["YT_TEST_STORE"] = UUID().uuidString
        app.launch()
        let quote = app.staticTexts["readingText"]
        XCTAssertTrue(quote.waitForExistence(timeout: 8))
        let first = quote.label
        app.buttons["Save favorite"].tap()
        quote.swipeUp()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: quote)
        wait(for: [changed], timeout: 3)

        app.terminate()
        app.launch()
        XCTAssertTrue(quote.waitForExistence(timeout: 8))
        XCTAssertEqual(quote.label, first)
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.staticTexts[first].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        app.buttons["Settings"].tap()
        app.buttons["Topics"].tap()
        XCTAssertTrue(app.buttons["Select all"].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        XCTAssertTrue(quote.waitForExistence(timeout: 3))
    }
}
