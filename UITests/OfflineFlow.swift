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
        func checkQuote(_ same: Bool) {
            let predicate = NSPredicate(format: same ? "label == %@" : "label != %@", first)
            let changed = XCTNSPredicateExpectation(predicate: predicate, object: quote)
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 3), .completed)
        }
        quote.swipeUp()
        checkQuote(false)
        quote.swipeDown()
        checkQuote(true)
        app.buttons["Save favorite"].tap()
        app.buttons["Next quote"].tap()
        checkQuote(false)
        app.buttons["Previous quote"].tap()
        checkQuote(true)
        app.terminate()
        app.launch()
        XCTAssertTrue(quote.waitForExistence(timeout: 8))
        checkQuote(true)
        XCTAssertTrue(app.buttons["Remove favorite"].exists)
        app.buttons["Favorites"].tap()
        XCTAssertTrue(app.staticTexts[first].waitForExistence(timeout: 3))
        let favorites = XCTAttachment(screenshot: app.screenshot())
        favorites.name = "Favorites"
        favorites.lifetime = .keepAlways
        add(favorites)
        app.buttons["Done"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Import quotes"].waitForExistence(timeout: 3))
        let settings = XCTAttachment(screenshot: app.screenshot())
        settings.name = "Settings"
        settings.lifetime = .keepAlways
        add(settings)
        app.buttons["Sage"].tap()
        XCTAssertTrue(app.buttons["Sage"].isSelected)
        app.buttons["Topics"].tap()
        XCTAssertTrue(app.buttons["Select all"].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()
        XCTAssertTrue(quote.waitForExistence(timeout: 4))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.7))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.7))
        start.press(forDuration: 0.15, thenDragTo: end)
        let flow = XCTAttachment(screenshot: app.screenshot())
        flow.name = "Sage drag"
        flow.lifetime = .keepAlways
        add(flow)
        checkQuote(true)
        for name in ["Favorites", "Settings", "Favorites", "Settings"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.waitForExistence(timeout: 4))
            button.tap()
            let done = app.buttons["Done"]
            XCTAssertTrue(done.waitForExistence(timeout: 3))
            if name == "Settings" {
                app.buttons["Indigo"].tap()
                XCTAssertTrue(app.buttons["Indigo"].isSelected)
            }
            done.tap()
        }
        XCTAssertTrue(quote.waitForExistence(timeout: 4))
        checkQuote(true)
        let indigo = XCTAttachment(screenshot: app.screenshot())
        indigo.name = "Indigo"
        indigo.lifetime = .keepAlways
        add(indigo)
    }
}
