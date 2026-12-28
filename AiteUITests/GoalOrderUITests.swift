import XCTest

final class GoalOrderUITests: XCTestCase {
    @MainActor
    func testFinishDateCycle() {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let app = XCUIApplication()
            let spanish = language == "es"
            app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", spanish ? "es_ES" : "en_US"]
            app.launch()
            let button = app.buttons["goalOrder"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            XCTAssertEqual(button.label, spanish ? "Ordenar metas por fecha de finalización" : "Sort goals by finish date")
            let custom = spanish ? "Personalizado" : "Custom"
            func row(_ name: String) -> XCUIElement {
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
            }
            func check(_ value: String, first: String, second: String) {
                XCTAssertEqual(button.value as? String, value)
                XCTAssertTrue(row(first).isHittable)
                XCTAssertLessThan(row(first).frame.minY, row(second).frame.minY)
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = language + "-" + value
                shot.lifetime = .keepAlways
                add(shot)
            }
            check(custom, first: "Bike", second: "Helmet")
            button.tap()
            check(spanish ? "Más próximas" : "Earliest first", first: "Trip", second: "Bike")
            if !spanish {
                row("Bike").press(forDuration: 0.7, thenDragTo: row("Trip"))
            }
            button.tap()
            check(spanish ? "Más lejanas" : "Latest first", first: "Camp", second: "Bike")
            button.tap()
            check(custom, first: "Bike", second: "Trip")
            XCTAssertLessThan(row("Helmet").frame.minY, row("Trip").frame.minY)
            if !spanish {
                row("Trip").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    .press(forDuration: 0.7, thenDragTo: row("Bike").coordinate(
                        withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
                XCTAssertLessThan(row("Trip").frame.minY, row("Bike").frame.minY)
                for _ in 0..<3 { button.tap() }
                XCTAssertEqual(button.value as? String, custom)
                XCTAssertLessThan(row("Trip").frame.minY, row("Bike").frame.minY)
            }
        }
    }
}
