//
//  AiteUITests.swift
//  AiteUITests
//
//  Created by Jose Tlacuilo on 22/03/25.
//

import XCTest

final class AiteUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testSettingsRoundTrip() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Savings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add Goal"].exists)
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Add Goal"].waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Available Savings"].exists)
        let date = app.staticTexts["Date"]
        let time = app.staticTexts["Time"]
        XCTAssertTrue(date.exists, app.debugDescription)
        XCTAssertTrue(time.exists)
        XCTAssertLessThan(date.frame.maxY, time.frame.minY)
        app.buttons["Add Saving Item"].tap()
        XCTAssertTrue(app.textFields["Description"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Add Goal"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Add Saving Item"].waitForNonExistence(timeout: 3))
        app.buttons["Add Goal"].tap()
        XCTAssertTrue(app.textFields["Goal Name"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}
