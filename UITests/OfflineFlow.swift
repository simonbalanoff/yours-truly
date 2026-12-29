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
        XCTAssertEqual(quote.label, first)
        app.buttons["Next quote"].tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", first), object: quote)
        wait(for: [changed], timeout: 3)
        let second = quote.label
        quote.swipeDown()
        XCTAssertEqual(quote.label, second)

        app.terminate()
        app.launch()
        XCTAssertTrue(quote.waitForExistence(timeout: 8))
        XCTAssertEqual(quote.label, second)
        app.buttons["Previous quote"].tap()
        XCTAssertEqual(quote.label, first)
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.staticTexts[first].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        app.buttons["Settings"].tap()
        app.buttons["Topics"].tap()
        app.buttons["Clear all"].tap()
        app.buttons["Confidence"].tap()
        app.buttons["applyTopics"].tap()
        app.buttons["Import quotes"].tap()
        XCTAssertTrue(app.buttons["Choose file"].waitForExistence(timeout: 3))
        app.buttons["Back to settings"].tap()
        for page in ["Support", "Privacy Policy"] {
            let button = app.buttons[page]
            if !button.isHittable { app.swipeUp() }
            button.tap()
            let title = page == "Support" ? "FAQ" : page
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 3))
            if page == "Support" {
                app.buttons["How do I import quotes?"].tap()
                XCTAssertTrue(app.staticTexts["Contact me"].exists)
            }
            app.buttons["Back to settings"].tap()
        }
        app.buttons["Done"].tap()
        XCTAssertTrue(quote.waitForExistence(timeout: 3))
    }
}
