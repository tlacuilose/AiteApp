import XCTest

final class GoalOrderUITests: XCTestCase {
    @MainActor
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
    }

    @MainActor
    private func select(_ title: String, in app: XCUIApplication, screenshot: String? = nil) {
        app.buttons["goalOrder"].tap()
        let choice = app.buttons[title]
        XCTAssertTrue(choice.exists || choice.waitForExistence(timeout: 3), app.debugDescription)
        if let screenshot { capture(screenshot) }
        choice.tap()
        XCTAssertTrue(!choice.exists || choice.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func testFinishDateMenu() {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let app = XCUIApplication()
            let spanish = language == "es"
            app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", spanish ? "es_ES" : "en_US",
                                   "-goalWaterEnabled", spanish ? "NO" : "YES"]
            app.launch()
            let button = app.buttons["goalOrder"]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            XCTAssertEqual(button.label, spanish ? "Ordenar y filtrar metas" : "Sort and filter goals")
            let custom = spanish ? "Personalizado" : "Custom"
            let early = spanish ? "Más próximas" : "Earliest first"
            let late = spanish ? "Más lejanas" : "Latest first"
            func check(_ value: String, _ names: [String]) {
                XCTAssertEqual(button.value as? String, value)
                let positions = names.map { row($0, in: app).frame.minY }
                XCTAssertLessThan(positions[0], positions[1])
                XCTAssertLessThan(positions[1], positions[2])
            }
            check(custom, ["Tent", "Kayak", "Map"])
            capture(language + "-custom")
            for cycle in 0..<(spanish ? 1 : 3) {
                select(early, in: app, screenshot: cycle == 0 ? language + "-menu" : nil)
                check(early, ["Map", "Tent", "Kayak"])
                if cycle == 0 {
                    capture(language + "-earliest")
                    row("Tent", in: app).press(forDuration: 0.7, thenDragTo: row("Map", in: app))
                }
                select(late, in: app, screenshot: cycle == 0 ? language + "-selected" : nil)
                check(late, ["Kayak", "Tent", "Map"])
                if cycle == 0 { capture(language + "-latest") }
                select(custom, in: app)
                check(custom, ["Tent", "Kayak", "Map"])
            }
        }
    }

    @MainActor
    func testHiddenPrefixAndDragRecovery() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalVisibility", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let trail = row("Trail", in: app)
        let rope = row("Rope", in: app)
        let gloves = row("Gloves", in: app)
        XCTAssertTrue(trail.waitForExistence(timeout: 5))
        select("Show Claimed", in: app)
        XCTAssertFalse(row("Boots", in: app).exists)
        capture("en-prefix")
        XCTAssertEqual(trail.frame.minX, rope.frame.minX, accuracy: 1)
        XCTAssertEqual(gloves.value as? String, "Waiting 100%")
        for _ in 0..<3 {
            // Drag down from the first row so normal scrolling keeps the drop target visible.
            trail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.7, thenDragTo: rope.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
            XCTAssertLessThan(trail.frame.minY, rope.frame.minY)
        }
        select("Show Claimed", in: app, screenshot: "en-filtered-menu")
        XCTAssertLessThan(trail.frame.minY, row("Boots", in: app).frame.minY)
        XCTAssertLessThan(row("Boots", in: app).frame.minY, row("Pack", in: app).frame.minY)
        capture("en-revealed")
        XCTAssertGreaterThan(rope.frame.minX, trail.frame.minX)
        row("Boots", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: trail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)))
        // The list can preserve the old top row as an anchor after the move.
        if !row("Boots", in: app).exists || !row("Boots", in: app).isHittable {
            row("Pack", in: app).swipeDown()
        }
        capture("en-reordered")
        XCTAssertTrue(row("Boots", in: app).waitForExistence(timeout: 3), app.debugDescription)
        XCTAssertLessThan(row("Boots", in: app).frame.minY, trail.frame.minY)
    }

    @MainActor
    func testAllHiddenAndRestore() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalVisibility", "-historyOnly", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 5))
        select("Show Completed", in: app)
        XCTAssertFalse(row("Hike", in: app).exists)
        XCTAssertTrue(row("Boots", in: app).exists)
        select("Show Claimed", in: app)
        XCTAssertTrue(app.staticTexts["All goals hidden. Change visibility in the sort menu."].exists)
        capture("en-empty")
        select("Show Completed", in: app, screenshot: "en-empty-menu")
        XCTAssertTrue(row("Hike", in: app).exists)
        XCTAssertFalse(row("Boots", in: app).exists)
        select("Show Claimed", in: app)
        XCTAssertTrue(row("Boots", in: app).exists)
    }

    @MainActor
    func testClaimWhileFilteredAndUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 5))
        select("Show Claimed", in: app)
        app.buttons.matching(identifier: "Claim").firstMatch.tap()
        XCTAssertTrue(row("Tent", in: app).waitForNonExistence(timeout: 3))
        XCTAssertTrue(row("Map", in: app).exists)
        select("Show Claimed", in: app)
        app.buttons["Undo Claim"].tap()
        XCTAssertTrue(row("Tent", in: app).value as? String == "Ready 100%")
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
