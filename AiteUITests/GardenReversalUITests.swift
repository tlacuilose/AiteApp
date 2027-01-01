import XCTest

final class GardenReversalUITests: XCTestCase {
    @MainActor
    func testPond() {
        continueAfterFailure = false
        for spanish in [false, true] {
            let app = XCUIApplication()
            let language = spanish ? "es" : "en"
            app.launchArguments = ["-testPond", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", spanish ? "es_MX" : "en_US"]
            let claim = app.buttons.matching(identifier: spanish ? "Asignar" : "Allocate")
            let undo = app.buttons.matching(identifier: spanish ? "Deshacer asignación" : "Undo allocation")
            let guide = app.buttons[spanish ? "Guía del jardín" : "Garden guide"]

            func capture(_ name: String) {
                Thread.sleep(forTimeInterval: 0.4)
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = "\(language)-\(name)"
                shot.lifetime = .keepAlways
                add(shot)
            }

            func check(_ name: String, pond: Bool) {
                XCTAssertTrue(guide.waitForExistence(timeout: 8))
                capture(name)
                guide.tap()
                let summary = app.staticTexts["guideSummary"]
                XCTAssertTrue(summary.waitForExistence(timeout: 5))
                XCTAssertEqual(summary.label.contains(spanish ? "estanque" : "pond"), pond, summary.label)
                capture(name + "-guide")
                app.buttons[spanish ? "Listo" : "Done"].tap()
            }

            app.launchArguments.append("-resetTestPond")
            app.launch()
            app.launchArguments.removeLast()
            check("before", pond: false)
            claim.firstMatch.tap()
            check("one", pond: false)
            claim.firstMatch.tap()
            check("pond", pond: true)
            undo.element(boundBy: 1).tap()
            check("undo", pond: false)
            app.terminate()
            app.launch()
            check("restart", pond: false)
            claim.firstMatch.tap()
            check("reclaim", pond: true)
            if !spanish {
                for title in ["Latest", "In Progress Only"] {
                    app.buttons["goalOrder"].tap()
                    let choice = app.buttons[title]
                    XCTAssertTrue(choice.waitForExistence(timeout: 4))
                    choice.tap()
                    XCTAssertTrue(choice.waitForNonExistence(timeout: 4))
                }
                XCTAssertFalse(undo.firstMatch.exists)
                check("filtered", pond: true)
            }
            app.terminate()
        }
    }

    @MainActor
    func testSelectedPlotRemovedByUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalScrolling", "-testGardenPaging", "-AppleLanguages", "(en)"]
        app.launch()
        let guide = app.buttons["Garden guide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        guide.tap()
        app.buttons["guidePlots"].tap()
        app.buttons["Plot 2"].tap()
        let summary = app.staticTexts["guideSummary"]
        let second = expectation(for: NSPredicate(format: "label CONTAINS %@", "4 plants"),
                                 evaluatedWith: summary)
        wait(for: [second], timeout: 6)
        app.buttons["Done"].tap()
        for _ in 0..<4 {
            app.buttons.matching(identifier: "Undo allocation").firstMatch.tap()
        }
        XCTAssertFalse(app.pageIndicators.firstMatch.exists)
        guide.tap()
        XCTAssertTrue(summary.waitForExistence(timeout: 5))
        XCTAssertTrue(summary.label.contains("10 plants"), summary.label)
        XCTAssertFalse(app.buttons["guidePlots"].exists)
    }
}
