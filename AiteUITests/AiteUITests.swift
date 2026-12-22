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
    func testMoneyFields() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        for goal in [true, false] {
            if !goal {
                app.buttons["Settings"].tap()
                XCTAssertTrue(app.buttons["Add Goal"].waitForNonExistence(timeout: 3))
            }
            app.buttons[goal ? "Add Goal" : "Add Saving Item"].tap()
            let name = app.textFields[goal ? "Goal Name" : "Description"]
            XCTAssertTrue(name.waitForExistence(timeout: 3))
            name.tap()
            name.typeText("Trip")
            let field = app.textFields[goal ? "Target Amount" : "Monthly Amount"]
            XCTAssertEqual(field.placeholderValue, "$0.00")
            XCTAssertFalse(app.buttons["Add"].isEnabled)
            field.tap()
            XCTAssertTrue((field.placeholderValue ?? "").isEmpty)
            field.typeText("4")
            XCTAssertEqual(field.value as? String, "4")
            XCTAssertTrue(app.buttons["Add"].isEnabled)
            field.typeText(".259")
            XCTAssertEqual(field.value as? String, "4.25")
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
            XCTAssertFalse(app.buttons["Add"].isEnabled)
            field.typeText("12")
            name.tap()
            XCTAssertEqual(field.value as? String, "$12.00")
            field.tap()
            XCTAssertEqual(field.value as? String, "12")
            app.buttons["Clear text"].tap()
            XCTAssertFalse(app.buttons["Add"].isEnabled)
            name.tap()
            XCTAssertEqual(field.placeholderValue, "$0.00")
            app.buttons["Cancel"].tap()
        }
    }

    @MainActor
    func testEuroAmount() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        app.buttons["Añadir meta"].tap()
        let field = app.textFields["Cantidad objetivo"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertEqual(field.placeholderValue, "0,00\u{00A0}€")
        field.tap()
        field.typeText("12,50")
        XCTAssertEqual(field.value as? String, "12,50")
        app.textFields["Nombre de la meta"].tap()
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertEqual(field.value as? String, "12,50\u{00A0}€")
        field.tap()
        XCTAssertEqual(field.value as? String, "12,5")
        app.buttons["Cancelar"].tap()
    }

    @MainActor
    func testClaimAfterOnlyForMoney() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.buttons["Add Goal"].tap()
        let follows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Claim after")).firstMatch
        XCTAssertTrue(follows.waitForExistence(timeout: 4))
        let help = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "drag it onto")).firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Sequence"].exists)
        app.segmentedControls.buttons["Timeframe"].tap()
        XCTAssertTrue(follows.waitForNonExistence(timeout: 3))
        XCTAssertFalse(help.exists)
        app.segmentedControls.buttons["Money"].tap()
        XCTAssertTrue(follows.waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testGardenLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let garden = app.descendants(matching: .any)["goalGarden"].firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 5))
        XCTAssertEqual(garden.frame.width, garden.frame.height, accuracy: 1)
        XCTAssertLessThanOrEqual(garden.frame.height, app.frame.height / 2)
        XCTAssertLessThan(garden.frame.maxY, app.staticTexts["Available Savings"].frame.minY)
        XCTAssertTrue(app.buttons["Add Goal"].isHittable)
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
