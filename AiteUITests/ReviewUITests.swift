import XCTest

@MainActor final class ReviewUITests: XCTestCase {
    func testFirstGoalDeclineAndUnavailableSync() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["Add Goal"].waitForExistence(timeout: 8))
        app.buttons["Add Goal"].tap()
        let name = app.textFields["Goal Name"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        name.typeText("Bike")
        let target = app.textFields["Target Amount"]
        target.tap()
        target.typeText("150")
        app.buttons["Add"].tap()
        let decline = app.alerts.buttons["Keep on This Device"]
        XCTAssertTrue(decline.waitForExistence(timeout: 5))
        decline.tap()
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 4))
        settings.tap()
        let toggle = app.switches["cloudSync"].firstMatch
        if !toggle.waitForExistence(timeout: 2) || !toggle.isHittable { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.alerts.buttons["Sync with iCloud"].tap()
        let ok = app.alerts.buttons["Ok"]
        XCTAssertTrue(ok.waitForExistence(timeout: 4))
        ok.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.navigationBars["Settings"].buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Add Goal"].waitForExistence(timeout: 4))
        XCTAssertFalse(decline.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Bike'")).firstMatch.waitForExistence(timeout: 3))
    }
}
