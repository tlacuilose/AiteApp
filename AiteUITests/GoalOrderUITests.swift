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

    @MainActor
    func testScrollLongSequenceAndMoveLastGoal() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalSequence", "-goalWaterEnabled", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        func stage(_ number: Int) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Stage \(number),")).firstMatch
        }
        XCTAssertTrue(stage(1).waitForExistence(timeout: 5))
        XCTAssertEqual(stage(1).value as? String, "In Progress 0%")
        // In landscape the list occupies only the trailing column.
        let listX = stage(1).frame.midX / app.frame.width
        let last = stage(12)
        // The list clips above the bottom safe area even when XCTest reports a hit.
        let bottom = app.frame.maxY
        for _ in 0..<6 {
            if last.exists && last.frame.maxY < bottom && last.isHittable { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: listX, dy: 0.85))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: listX, dy: 0.45)))
        }
        XCTAssertTrue(last.isHittable)
        XCTAssertLessThan(last.frame.maxY, bottom)
        XCTAssertEqual(last.frame.minX, stage(11).frame.minX, accuracy: 1)
        func capture(_ name: String) {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
        }
        capture("en-sequence-end")
        let center = CGVector(dx: 0.5, dy: 0.5)
        last.coordinate(withNormalizedOffset: center)
            .press(forDuration: 0.8, thenDragTo: stage(10).coordinate(withNormalizedOffset: center),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        let moved = NSPredicate { _, _ in last.frame.minY < stage(11).frame.minY }
        let reordered = XCTNSPredicateExpectation(predicate: moved, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [reordered], timeout: 3), .completed)
        capture("en-after-drag")
    }
}
