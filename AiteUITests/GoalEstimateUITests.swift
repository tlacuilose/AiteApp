import XCTest

@MainActor
final class GoalEstimateUITests: XCTestCase {
    private func capture(_ name: String) {
        Thread.sleep(forTimeInterval: 0.5)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
    }

    private func flip(_ toggle: XCUIElement) {
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
    }

    func testLocalizedTimeframes() {
        checkTimeframes(large: false)
    }

    func testAccessibleWaterTimeframes() {
        checkTimeframes(large: true)
    }

    private func checkTimeframes(large: Bool) {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let es = language == "es"
            let app = XCUIApplication()
            app.launchArguments = ["-testEstimates", "-resetEstimates", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", es ? "es_ES" : "en_GB"]
            if large {
                app.launchArguments += ["-UIPreferredContentSizeCategoryName",
                                        "UICTContentSizeCategoryAccessibilityM"]
            } else {
                app.launchArguments += ["-goalWaterEnabled", "NO"]
            }
            let prefix = language + (large ? "-large-water" : "")
            app.launch()
            let piano = row("Piano", in: app)
            XCTAssertTrue(piano.waitForExistence(timeout: 8))
            let duration = es ? "3 Meses" : "3 Months"
            let estimate = es ? "Fecha estimada" : "Estimated"
            XCTAssertTrue(piano.label.contains(duration), piano.label)
            XCTAssertTrue(piano.label.contains(estimate), piano.label)
            XCTAssertNil(piano.label.range(of: #"[0-9]:[0-9]"#, options: .regularExpression))
            let mixed = es ? "1 Año 3 Meses 2 Semanas 1 Día" : "1 Year 3 Months 2 Weeks 1 Day"
            XCTAssertEqual(row("Ruta", in: app).label, "Ruta, " + mixed)
            capture(prefix + "-timeline-on")
            if large {
                XCUIDevice.shared.orientation = .landscapeLeft
                capture(prefix + "-landscape")
                XCUIDevice.shared.orientation = .portrait
            }
            piano.tap()
            let toggle = app.switches[es ? "Mostrar fecha estimada de cumplimiento" : "Show estimated completion date"].firstMatch
            if large { app.swipeUp() }
            XCTAssertTrue(toggle.waitForExistence(timeout: 4), app.debugDescription)
            XCTAssertEqual(toggle.value as? String, "1")
            if !toggle.isHittable { app.swipeUp() }
            capture(prefix + "-editor-on")
            flip(toggle)
            XCTAssertEqual(toggle.value as? String, "0")
            capture(prefix + "-editor-off")
            app.buttons[es ? "Guardar" : "Save"].tap()
            XCTAssertTrue(piano.waitForExistence(timeout: 4))
            XCTAssertEqual(piano.label, "Piano, " + duration)
            capture(prefix + "-timeline-off")
            app.terminate()
        }
    }

    func testNewGoalsAndRelaunch() {
        XCUIDevice.shared.orientation = .portrait
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testEstimates", "-resetEstimates", "-emptyGoals", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let toggle = app.switches["Show estimated completion date"].firstMatch
        let add = app.buttons["Add Goal"]
        for name in ["Bike", "Run"] {
            XCTAssertTrue(add.waitForExistence(timeout: 7))
            add.tap()
            XCTAssertTrue(toggle.waitForExistence(timeout: 4))
            XCTAssertEqual(toggle.value as? String, "1")
            if name == "Run" {
                app.segmentedControls.buttons["Timeframe"].tap()
                XCTAssertEqual(toggle.value as? String, "1")
                flip(toggle)
                app.segmentedControls.buttons["Amount"].tap()
                XCTAssertEqual(toggle.value as? String, "0")
                app.segmentedControls.buttons["Timeframe"].tap()
                XCTAssertEqual(toggle.value as? String, "0")
                app.steppers.firstMatch.buttons.element(boundBy: 1).tap()
            } else {
                let amount = app.textFields["Goal amount"]
                amount.tap()
                amount.typeText("500")
            }
            let field = app.textFields["Goal Name"]
            field.tap()
            field.typeText(name)
            app.buttons["Add"].tap()
            XCTAssertTrue(row(name, in: app).waitForExistence(timeout: 4))
        }
        app.launchArguments.removeAll { $0 == "-resetEstimates" }
        app.launch()
        let run = row("Run", in: app)
        let bike = row("Bike", in: app)
        XCTAssertTrue(run.waitForExistence(timeout: 7))
        XCTAssertEqual(run.label, "Run, 1 Day")
        XCTAssertTrue(bike.label.contains("Estimated"))
        for item in [run, bike] {
            let original = item.label
            item.tap()
            XCTAssertTrue(toggle.waitForExistence(timeout: 4))
            if !toggle.isHittable { app.swipeUp() }
            flip(toggle)
            app.buttons["Cancel"].tap()
            XCTAssertTrue(item.waitForExistence(timeout: 4))
            XCTAssertEqual(item.label, original)
            item.tap()
            if !toggle.isHittable { app.swipeUp() }
            flip(toggle)
            app.buttons["Save"].tap()
        }
        app.launch()
        XCTAssertTrue(run.waitForExistence(timeout: 7))
        XCTAssertTrue(run.label.contains("Estimated"))
        XCTAssertTrue((run.value as? String)?.contains("Completed") == true)
        XCTAssertFalse(bike.label.contains("Estimated"))
        capture("completed")
    }

    func testMissingStart() {
        let app = XCUIApplication()
        app.launchArguments = ["-testEstimates", "-resetEstimates", "-noStart", "-AppleLanguages", "(en)"]
        app.launch()
        let piano = row("Piano", in: app)
        XCTAssertTrue(piano.waitForExistence(timeout: 7))
        XCTAssertEqual(piano.label, "Piano, 3 Months, Set a savings start date")
        XCTAssertTrue(row("Kayak", in: app).label.contains("Set a savings start date"))
        capture("no-start")
    }
}
