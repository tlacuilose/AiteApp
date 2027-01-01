import XCTest

@MainActor final class AllocationUITests: XCTestCase {
    func testEnglishPlan() { checkPlan(spanish: false) }
    func testSpanishPlan() { checkPlan(spanish: true) }

    private func checkPlan(spanish: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        let language = spanish ? "es" : "en"
        app.launchArguments = ["-isolatedUI", "-testGardenPlacement", "-AppleLanguages", "(\(language))",
                               "-AppleLocale", spanish ? "es_MX" : "en_US"]
        app.launch()
        defer { app.terminate() }
        func capture(_ screen: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.lifetime = .keepAlways
            shot.name = "\(language)-\(screen)"
            add(shot)
        }
        let allocate = app.buttons[spanish ? "Asignar" : "Allocate"]
        XCTAssertTrue(allocate.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[spanish ? "MXN" : "USD"].exists)
        let undo = app.buttons["undoLastAllocation"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        capture("automatic")
        app.buttons[spanish ? "Cerrar" : "Dismiss"].tap()
        allocate.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        let feedback = app.descendants(matching: .any)["allocationFeedback"].firstMatch
        XCTAssertTrue(feedback.label.contains("145"), feedback.label)
        capture("allocation")
        undo.tap()
        XCTAssertTrue(allocate.waitForExistence(timeout: 4))
        capture("ready")
        let settings = spanish ? "Ajustes" : "Settings"
        app.buttons[settings].tap()
        let work = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Work'")).firstMatch
        XCTAssertTrue(work.waitForExistence(timeout: 5))
        capture("settings")
        work.tap()
        let field = app.textFields[spanish ? "Ahorro mensual previsto" : "Planned per month"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "90")
        let shortfall = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@",
                                                           spanish ? "Faltan" : "short")).firstMatch
        XCTAssertTrue(shortfall.waitForExistence(timeout: 4))
        XCTAssertTrue(shortfall.label.contains("20.43"), shortfall.label)
        capture("preview")
        app.buttons[spanish ? "Guardar" : "Save"].tap()
        let done = app.navigationBars[settings].buttons[spanish ? "Listo" : "Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.staticTexts[spanish ? "No le debes nada a Aite." :
                                        "You don’t owe Aite anything."].waitForExistence(timeout: 4))
        capture("shortfall")
        app.buttons[spanish ? "Añadir meta" : "Add Goal"].tap()
        let reserve = app.switches[spanish ? "Apartar desde ahora" : "Reserve early"].firstMatch
        XCTAssertTrue(reserve.waitForExistence(timeout: 5))
        reserve.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(reserve.value as? String, "1")
        capture("reserve")
        app.buttons[spanish ? "Cancelar" : "Cancel"].tap()
    }
}
