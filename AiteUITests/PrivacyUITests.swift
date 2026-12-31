import XCTest

@MainActor final class PrivacyUITests: XCTestCase {
    func testPrivateByDefaultAndPolicy() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        for spanish in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-isolatedUI", "-AppleLanguages", spanish ? "(es)" : "(en)",
                                   "-AppleLocale", spanish ? "es_MX" : "en_US"]
            app.launch()
            let settings = app.buttons["gearshape"].firstMatch
            XCTAssertTrue(settings.waitForExistence(timeout: 8))
            settings.tap()
            let explanation = app.staticTexts["savingsExplanation"].firstMatch
            XCTAssertTrue(explanation.waitForExistence(timeout: 4))
            XCTAssertTrue(explanation.label.contains(spanish ? "30,44" : "30.44"))
            XCTAssertTrue(explanation.isHittable)
            let toggle = app.switches["cloudSync"].firstMatch
            if !toggle.waitForExistence(timeout: 2) || !toggle.isHittable { app.swipeUp() }
            XCTAssertEqual(toggle.value as? String, "0")
            XCTAssertFalse(app.buttons["syncNow"].exists)
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
            let cancel = app.alerts.buttons[spanish ? "Cancelar" : "Cancel"]
            XCTAssertTrue(cancel.waitForExistence(timeout: 4))
            cancel.tap()
            XCTAssertEqual(toggle.value as? String, "0")
            let policy = app.buttons["privacyPolicy"]
            if !policy.isHittable || policy.frame.maxY > app.frame.maxY - 44 { app.swipeUp() }
            policy.tap()
            XCTAssertTrue(app.navigationBars[spanish ? "Política de privacidad" : "Privacy Policy"].waitForExistence(timeout: 4))
            app.swipeUp()
            let support = app.descendants(matching: .any)["supportEmail"].firstMatch
            XCTAssertTrue(support.waitForExistence(timeout: 3))
            XCTAssertEqual(support.label, "cuentas.andar@outlook.com")
            XCTAssertTrue(support.isHittable)
            app.terminate()
        }
    }
}

extension PrivacyUITests {
    func testPullRefreshFromEmptyGoals() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-testPullRefresh", "-AppleLanguages", "(en)"]
        app.launch()
        let empty = app.staticTexts["No goals yet"]
        XCTAssertTrue(empty.waitForExistence(timeout: 8))
        // Pull through the centered label with enough travel to trigger the native refresh.
        let list = app.collectionViews.firstMatch
        let start = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.34))
        let end = list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Refresh fixture")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
    }
}

extension PrivacyUITests {
    func testSyncNowFromSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-testPullRefresh", "-AppleLanguages", "(es)", "-AppleLocale", "es_MX"]
        app.launch()
        let settings = app.buttons["gearshape"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        settings.tap()
        let button = app.buttons["syncNow"]
        if !button.waitForExistence(timeout: 3) || !button.isHittable { app.swipeUp() }
        XCTAssertEqual(button.label, "Sincronizar ahora")
        button.tap()
        app.buttons["Listo"].firstMatch.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Refresh fixture")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
    }
}
