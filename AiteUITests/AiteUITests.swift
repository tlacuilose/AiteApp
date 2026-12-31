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
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        for goal in [true, false] {
            if !goal {
                app.buttons["Settings"].tap()
                XCTAssertTrue(app.buttons["Add Saving Item"].waitForExistence(timeout: 3))
            }
            app.buttons[goal ? "Add Goal" : "Add Saving Item"].tap()
            let name = app.textFields[goal ? "Goal Name" : "Description"]
            XCTAssertTrue(name.waitForExistence(timeout: 3))
            name.tap()
            name.typeText("Trip")
            let field = app.textFields[goal ? "Target Amount" : "Monthly Amount"]
            XCTAssertEqual(field.placeholderValue, "0.00 coins")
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
            XCTAssertEqual(field.value as? String, "12.00 coins")
            field.tap()
            XCTAssertEqual(field.value as? String, "12")
            app.buttons["Clear text"].tap()
            XCTAssertFalse(app.buttons["Add"].isEnabled)
            name.tap()
            XCTAssertEqual(field.placeholderValue, "0.00 coins")
            app.buttons["Cancel"].tap()
        }
    }

    @MainActor
    func testSpanishCoinAmount() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        app.buttons["Añadir meta"].tap()
        let field = app.textFields["Cantidad objetivo"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertEqual(field.placeholderValue, "0,00 monedas")
        field.tap()
        field.typeText("12,50")
        XCTAssertEqual(field.value as? String, "12,50")
        app.textFields["Nombre de la meta"].tap()
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertEqual(field.value as? String, "12,50 monedas")
        field.tap()
        XCTAssertEqual(field.value as? String, "12,5")
        app.buttons["Cancelar"].tap()
    }

    @MainActor
    func testClaimAfterOnlyForMoney() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.buttons["Add Goal"].tap()
        let follows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Claim after")).firstMatch
        XCTAssertTrue(follows.waitForExistence(timeout: 4))
        let help = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "drag it onto")).firstMatch
        // In landscape the sequence help can start below the visible form.
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        if !help.exists {
            lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTAssertTrue(help.waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["Sequence"].exists)
        if !app.segmentedControls.buttons["Timeframe"].exists {
            upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        app.segmentedControls.buttons["Timeframe"].tap()
        XCTAssertTrue(follows.waitForNonExistence(timeout: 3))
        XCTAssertFalse(help.exists)
        app.segmentedControls.buttons["Coins"].tap()
        XCTAssertTrue(follows.waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testGardenPaging() {
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalScrolling", "-testGardenPaging"]
        app.launch()
        let pages = app.pageIndicators.firstMatch
        XCTAssertTrue(pages.waitForExistence(timeout: 8))
        let first = pages.value as? String
        XCTAssertNotNil(first)
        let garden = app.descendants(matching: .any)["goalGarden"].firstMatch
        let start = garden.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let end = garden.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end)
        XCTAssertNotEqual(first, pages.value as? String)
        end.press(forDuration: 0.1, thenDragTo: start)
        XCTAssertEqual(first, pages.value as? String)
    }

    @MainActor
    func testGuideSummaryFollowsPlotInBothLanguages() {
        for spanish in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-testGoalScrolling", "-testGardenPaging",
                                   "-AppleLanguages", spanish ? "(es)" : "(en)",
                                   "-AppleLocale", spanish ? "es_MX" : "en_US"]
            if spanish {
                app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
            }
            app.launch()
            let guide = app.buttons[spanish ? "Guía del jardín" : "Garden guide"]
            XCTAssertTrue(guide.waitForExistence(timeout: 8))
            guide.tap()
            let summary = app.staticTexts["guideSummary"]
            for (plot, count) in [(1, 10), (2, 4)] {
                if plot == 2 {
                    app.buttons["guidePlots"].tap()
                    app.buttons[spanish ? "Parcela 2" : "Plot 2"].tap()
                }
                let phrase = "\(count) " + (spanish ? "plantas" : "plants")
                let updated = NSPredicate(format: "label CONTAINS %@", phrase)
                let ready = expectation(for: updated, evaluatedWith: summary)
                wait(for: [ready], timeout: 6)
                XCTAssertFalse(summary.label.contains("%"))
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "Guide-\(spanish ? "es" : "en")-\(plot)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
    }

    @MainActor
    func testGardenGuide() {
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalScrolling", "-testGardenPaging"]
        app.launch()
        let guide = app.buttons["Garden guide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        guide.tap()
        XCTAssertTrue(app.staticTexts["guideSummary"].waitForExistence(timeout: 5))
        let picker = app.buttons["guidePlots"]
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        let photo = app.buttons["guidePhoto"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 3))
        let original = photo.label
        photo.tap()
        XCTAssertNotEqual(photo.label, original)
        photo.tap()
        let first = picker.label
        picker.tap()
        app.buttons["Plot 2"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        XCTAssertNotEqual(first, picker.label)
        app.buttons["Done"].tap()
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        guide.tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        XCTAssertNotEqual(first, picker.label)
    }

    func testGardenLayout() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let garden = app.descendants(matching: .any)["goalGarden"].firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 5))
        let amount = app.staticTexts["Available Savings"]
        XCTAssertEqual(app.staticTexts.matching(identifier: "Available Savings").count, 1)
        XCTAssertTrue((amount.value as? String)?.contains("coins") == true)
        let device = XCUIDevice.shared
        let original = device.orientation
        defer { device.orientation = original }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft, .portrait] {
            device.orientation = orientation
            let add = app.buttons["Add Goal"]
            XCTAssertTrue(add.wait(for: \.isHittable, toEqual: true, timeout: 5))
            XCTAssertTrue(app.buttons["Settings"].isHittable)
            XCTAssertTrue(app.buttons["Garden guide"].isHittable)
            XCTAssertTrue(garden.frame.contains(amount.frame))
            if app.frame.width < 620 {
                XCTAssertEqual(garden.frame.width, app.frame.width, accuracy: 1)
                XCTAssertEqual(garden.frame.maxY, app.frame.midY, accuracy: 1)
                XCTAssertEqual(amount.frame.midX, garden.frame.midX, accuracy: 2)
                XCTAssertEqual(amount.frame.midY, garden.frame.midY, accuracy: 8)
                XCTAssertGreaterThanOrEqual(add.frame.minY, garden.frame.maxY)
            } else {
                XCTAssertEqual(garden.frame.height, app.frame.height, accuracy: 1)
                XCTAssertGreaterThanOrEqual(app.staticTexts["Goals"].frame.minX, garden.frame.maxX)
            }
        }
    }

    @MainActor
    func testSlowSwipeOnGoalScrollsOnlyTheList() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-testGoalScrolling"]
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Test-2,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        let amount = app.staticTexts["Available Savings"]
        let balanceFrame = amount.frame
        let initialY = row.frame.minY
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -110)),
                    withVelocity: .slow, thenHoldForDuration: 0.1)
        XCTAssertLessThan(row.frame.minY, initialY - 40)
        XCTAssertEqual(amount.frame, balanceFrame)
        XCTAssertTrue(app.buttons["Add Goal"].isHittable)
    }

    @MainActor
    func testWaterEffectPersists() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-testLiveSavings"]
        let toggle = app.switches["goalWaterToggle"].firstMatch
        func capture(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        // Only the first launch clears the isolated preference. Both later launches read saved values.
        for (index, expected) in ["1", "0", "1"].enumerated() {
            if index == 0 { app.launchArguments.append("-resetTestWaterEffect") }
            app.launch()
            app.launchArguments.removeAll { $0 == "-resetTestWaterEffect" }
            let settings = app.buttons["Settings"]
            XCTAssertTrue(settings.waitForExistence(timeout: 5))
            capture("water-launch-\(index)")
            settings.tap()
            if app.frame.width > app.frame.height {
                XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
                start.press(forDuration: 0.05, thenDragTo: app.coordinate(
                    withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)))
            }
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            XCTAssertEqual(toggle.value as? String, expected)
            if index == 2 { break }
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            XCTAssertEqual(toggle.value as? String, expected == "1" ? "0" : "1")
            app.buttons["Done"].tap()
            XCTAssertTrue(app.buttons["Add Goal"].waitForExistence(timeout: 5))
            XCTAssertTrue(settings.wait(for: \.isHittable, toEqual: true, timeout: 5))
            capture("water-changed-\(index)")
            app.terminate()
        }
    }

    @MainActor
    func testSettingsRoundTrip() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Planning coins"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add Goal"].exists)
        app.buttons["Settings"].tap()
        let bar = app.navigationBars["Settings"]
        XCTAssertTrue(bar.waitForExistence(timeout: 3))
        let title = bar.staticTexts["Settings"]
        XCTAssertEqual(title.frame.midX, bar.frame.midX, accuracy: 1)
        XCTAssertTrue(bar.buttons["Done"].isHittable)
        // A sheet keeps Home mounted behind Settings.
        XCTAssertFalse(app.buttons["Add Goal"].isHittable)
        XCTAssertFalse(app.staticTexts["Available Savings"].isHittable)
        let date = app.staticTexts["Date"]
        let time = app.staticTexts["Time"]
        XCTAssertTrue(date.exists, app.debugDescription)
        XCTAssertTrue(time.exists)
        XCTAssertLessThan(date.frame.maxY, time.frame.minY)
        XCTAssertTrue(app.staticTexts["Starting from"].exists)
        let items = app.staticTexts["Saving by"]
        let add = app.buttons["Add Saving Item"]
        XCTAssertTrue(items.exists)
        XCTAssertGreaterThan(add.frame.minX, items.frame.maxX)
        XCTAssertEqual(add.frame.midY, items.frame.midY, accuracy: 4)
        XCTAssertTrue(app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH 'Monthly plan' AND label ENDSWITH 'coins'")
        ).firstMatch.exists)
        add.tap()
        XCTAssertTrue(app.textFields["Description"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
        bar.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Add Goal"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Add Saving Item"].waitForNonExistence(timeout: 3))
        app.buttons["Settings"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 3))
        let header = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.9))
        header.press(forDuration: 0.1, thenDragTo: bottom)
        XCTAssertTrue(bar.waitForNonExistence(timeout: 3))
        app.buttons["Add Goal"].tap()
        XCTAssertTrue(app.textFields["Goal Name"].waitForExistence(timeout: 3))
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testLiveSavings() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-testLiveSavings"]
        app.launch()
        let amount = app.staticTexts["Available Savings"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        let initial = try XCTUnwrap(amount.value as? String)
        let change = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", initial), object: amount)
        wait(for: [change], timeout: 4)
        let beforeSwitch = try XCTUnwrap(amount.value as? String)
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertNotEqual(amount.value as? String, beforeSwitch)
    }

    @MainActor
    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                let app = XCUIApplication()
                app.launchArguments = ["-isolatedUI"]
                app.launch()
            }
        }
    }
}

extension AiteUITests {
    @MainActor
    func testGrowthKeepsLocalizedGoalValue() throws {
        for (language, status) in [("en", "Claimed"), ("es", "Reclamada")] {
            let app = XCUIApplication()
            app.launchArguments = [
                "-testGoalScrolling", "-testGardenPaging", "-AppleLanguages", "(\(language))",
                "-AppleLocale", language == "en" ? "en_US" : "es_ES"
            ]
            app.launch()
            let firstGoal = app.buttons.matching(
                NSPredicate(format: "label CONTAINS %@", "Test-0")
            ).firstMatch
            XCTAssertTrue(firstGoal.waitForExistence(timeout: 8))
            let value = try XCTUnwrap(firstGoal.value as? String)
            XCTAssertTrue(value.contains(status), value)
            XCTAssertTrue(value.contains(language == "en" ? "In the garden" : "En el jardín"), value)
            XCTAssertTrue(value.contains("100"), value)
            XCTAssertEqual(app.descendants(matching: .any).matching(
                NSPredicate(format: "label CONTAINS %@", "percent grown")
            ).count, 0)
        }
    }

    @MainActor
    func testGardenPlacementFollowsClaimAndUndo() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-testGardenPlacement", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        func row(_ name: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        }

        let trip = row("Trip")
        XCTAssertTrue(trip.waitForExistence(timeout: 8))
        let ready = try XCTUnwrap(trip.value as? String)
        XCTAssertTrue(ready.contains("Ready") && ready.contains("100"), ready)
        XCTAssertFalse(ready.contains("In the garden"))
        let week = try XCTUnwrap(row("Week").value as? String)
        XCTAssertTrue(week.contains("Completed") && week.contains("In the garden"), week)
        let bike = try XCTUnwrap(row("Bike").value as? String)
        XCTAssertTrue(bike.contains("Claimed") && bike.contains("In the garden"), bike)

        app.buttons["Claim"].tap()
        let claimed = try XCTUnwrap(trip.value as? String)
        XCTAssertTrue(claimed.contains("Claimed") && claimed.contains("In the garden"), claimed)
        // The covered Credit has its own Undo button above Trip in Earliest.
        let undo = app.buttons.matching(identifier: "Undo Claim").allElementsBoundByIndex
        let tripY = trip.frame.midY
        try XCTUnwrap(undo.min { abs($0.frame.midY - tripY) < abs($1.frame.midY - tripY) }).tap()
        XCTAssertEqual(trip.value as? String, ready)
    }
}

extension AiteUITests {
    @MainActor
    func testWaterTileOpensGoalAndKeepsLocalizedProgress() throws {
        for language in ["en", "es"] {
            let app = XCUIApplication()
            let spanish = language == "es"
            app.launchArguments = ["-testGardenPlacement", "-goalWaterEnabled", "YES",
                                   "-AppleLanguages", "(\(language))", "-AppleLocale", spanish ? "es_ES" : "en_US"]
            app.launch()
            let week = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Week,")).firstMatch
            XCTAssertTrue(week.waitForExistence(timeout: 8))
            let value = try XCTUnwrap(week.value as? String)
            XCTAssertTrue(value.contains(spanish ? "Completada" : "Completed"), value)
            XCTAssertTrue(value.contains(spanish ? "En el jardín" : "In the garden"), value)
            XCTAssertTrue(value.contains("100"), value)
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "water-" + language
            shot.lifetime = .keepAlways
            add(shot)
            week.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
            XCTAssertTrue(app.textFields[spanish ? "Nombre de la meta" : "Goal Name"].waitForExistence(timeout: 5))
        }
    }
}

extension AiteUITests {
    @MainActor
    func testPlanningCoins() {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let spanish = language == "es"
            let app = XCUIApplication()
            app.launchArguments = ["-isolatedUI", "-testGardenPlacement", "-AppleLanguages",
                                   "(\(language))", "-AppleLocale", spanish ? "es_ES" : "en_US"]
            app.launch()
            defer { app.terminate() }
            func capture(_ screen: String) {
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = "\(language)-\(screen)"
                shot.lifetime = .keepAlways
                add(shot)
            }
            let balance = app.staticTexts[spanish ? "Ahorros disponibles" : "Available Savings"]
            XCTAssertTrue(balance.waitForExistence(timeout: 8))
            let unit = spanish ? "monedas" : "coins"
            XCTAssertTrue((balance.value as? String)?.contains(unit) == true)
            let bike = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Bike'")).firstMatch
            XCTAssertTrue(bike.waitForExistence(timeout: 4))
            XCTAssertTrue(bike.label.contains(unit), bike.label)
            capture("garden")
            app.buttons[spanish ? "Ajustes" : "Settings"].tap()
            XCTAssertTrue(app.staticTexts["savingsExplanation"].waitForExistence(timeout: 5))
            capture("settings")
        }
    }
}
