import XCTest

final class GoalOrderUITests: XCTestCase {
    @MainActor
    private func capture(_ name: String) {
        // UIKit exposes menu elements before the compact presentation finishes animating.
        Thread.sleep(forTimeInterval: 0.5)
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
        let choice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        XCTAssertTrue(choice.exists || choice.waitForExistence(timeout: 3), app.debugDescription)
        if let screenshot { capture(screenshot) }
        choice.tap()
        XCTAssertTrue(!choice.exists || choice.waitForNonExistence(timeout: 3))
    }

    @MainActor
    func testSequenceRanking() {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let app = XCUIApplication()
            let spanish = language == "es"
            app.launchArguments = ["-isolatedUI", "-testSequenceRanking", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", spanish ? "es_ES" : "en_US"]
            app.launch()
            XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 10))
            let head = row("Boots", in: app)
            let tail = row("Pack", in: app)
            let trip = row("Trip", in: app)
            func check(_ stage: String, sequenceFirst: Bool) {
                XCTAssertLessThan(head.frame.minY, tail.frame.minY)
                if sequenceFirst { XCTAssertLessThan(tail.frame.minY, trip.frame.minY) }
                else { XCTAssertLessThan(trip.frame.minY, head.frame.minY) }
                capture(language + "-" + stage)
            }
            check("ready", sequenceFirst: true)
            app.buttons[spanish ? "Asignar" : "Allocate"].tap()
            check("claimed", sequenceFirst: false)
            select(spanish ? "Después" : "Latest", in: app)
            check("latest", sequenceFirst: true)
            app.buttons[spanish ? "Deshacer asignación" : "Undo allocation"].tap()
            check("undo", sequenceFirst: true)
            select(spanish ? "Manual" : "Custom", in: app)
            check("custom", sequenceFirst: false)
            select(spanish ? "Antes" : "Earliest", in: app)
            check("restored", sequenceFirst: true)
        }
    }

    @MainActor
    func testMenuGuidance() {
        continueAfterFailure = false
        for language in ["en", "es"] {
            let app = XCUIApplication()
            let spanish = language == "es"
            app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(\(language))",
                                   "-AppleLocale", spanish ? "es_ES" : "en_US"]
            app.launch()
            let button = app.buttons["goalOrder"]
            XCTAssertTrue(button.waitForExistence(timeout: 7))
            let title = spanish ? "Solo en curso" : "In Progress Only"
            let hint = spanish ? "Arrastra en Manual sin filtro." : "Drag in Custom with the filter off."
            for state in ["off", "on"] {
                button.tap()
                let filter = app.buttons[title]
                XCTAssertTrue(filter.waitForExistence(timeout: 3), app.debugDescription)
                capture(language + "-" + state)
                let note = app.buttons[hint]
                XCTAssertTrue(note.exists, app.debugDescription)
                XCTAssertFalse(note.isEnabled)
                XCTAssertGreaterThan(note.frame.minY, filter.frame.minY)
                filter.tap()
                XCTAssertTrue(filter.waitForNonExistence(timeout: 3))
            }
        }
    }

    @MainActor
    func testAccessibleMenu() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
        app.launch()
        let menu = app.buttons["goalOrder"]
        XCTAssertTrue(menu.waitForExistence(timeout: 7))
        XCTAssertEqual(menu.label, "Ordenar y filtrar metas")
        select("Solo en curso", in: app, screenshot: "es-large")
        XCTAssertEqual(menu.value as? String, "Antes, Solo en curso")
        select("Después", in: app, screenshot: "es-large-on")
        XCTAssertEqual(menu.value as? String, "Después, Solo en curso")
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
            let custom = spanish ? "Manual" : "Custom"
            let early = spanish ? "Antes" : "Earliest"
            let late = spanish ? "Después" : "Latest"
            func check(_ value: String, _ names: [String]) {
                XCTAssertEqual(button.value as? String, value)
                let positions = names.map { row($0, in: app).frame.minY }
                XCTAssertLessThan(positions[0], positions[1])
                XCTAssertLessThan(positions[1], positions[2])
            }
            check(early, ["Map", "Tent", "Kayak"])
            select(custom, in: app, screenshot: language + "-default")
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
    func testFilteredSequenceAndRestoration() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalVisibility", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let menu = app.buttons["goalOrder"]
        XCTAssertTrue(menu.waitForExistence(timeout: 7))
        for mode in ["Custom", "Earliest", "Latest"] {
            select(mode, in: app)
            let boots = row("Boots", in: app)
            let pack = row("Pack", in: app)
            XCTAssertLessThan(boots.frame.minY, pack.frame.minY)
            capture("en-sequence-" + mode)
            select("In Progress Only", in: app)
            XCTAssertEqual(menu.value as? String, mode + ", In Progress Only")
            for name in ["Boots", "Pack", "Rope", "Trail", "Gloves", "Hike"] {
                XCTAssertFalse(row(name, in: app).exists)
            }
            let tent = row("Tent", in: app)
            let trip = row("Trip", in: app)
            XCTAssertTrue(tent.wait(for: \.isHittable, toEqual: true, timeout: 4))
            XCTAssertTrue(trip.isHittable)
            XCTAssertTrue(tent.label.contains("Follows Gloves"))
            XCTAssertFalse(app.buttons["Allocate"].exists)
            capture("en-filtered-" + mode)
            if mode == "Custom" {
                trip.press(forDuration: 0.7, thenDragTo: tent)
                XCTAssertLessThan(tent.frame.minY, trip.frame.minY)
            }
            select("In Progress Only", in: app, screenshot: mode == "Custom" ? "en-filter-menu" : nil)
            XCTAssertEqual(menu.value as? String, mode)
            XCTAssertTrue(boots.exists && pack.exists)
        }
    }

    @MainActor
    func testMixedDrag() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testMixedDrag", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let tent = row("Tent", in: app)
        let trail = row("Trail", in: app)
        let map = row("Map", in: app)
        let pack = row("Pack", in: app)
        XCTAssertTrue(tent.waitForExistence(timeout: 7))
        select("Custom", in: app)
        func move(_ source: XCUIElement, before target: XCUIElement) {
            source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.7, thenDragTo: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)),
                       withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        capture("en-before-drag")
        move(tent, before: map)
        XCTAssertLessThan(tent.frame.minY, map.frame.minY)
        move(trail, before: tent)
        XCTAssertLessThan(trail.frame.minY, tent.frame.minY)
        move(pack, before: tent)
        XCTAssertLessThan(trail.frame.minY, pack.frame.minY)
        XCTAssertLessThan(pack.frame.minY, tent.frame.minY)
        XCTAssertLessThan(tent.frame.minY, map.frame.minY)
        capture("en-cross-status")
    }

    @MainActor
    func testClaimOrder() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testClaimOrder", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 7))
        for mode in ["Earliest", "Latest", "Custom"] {
            if mode != "Earliest" { select(mode, in: app) }
            let first = row(mode == "Earliest" ? "Map" : "Tent", in: app)
            let middle = row("Pack", in: app)
            let last = row(mode == "Earliest" ? "Tent" : "Map", in: app)
            func check(_ stage: String) {
                XCTAssertLessThan(first.frame.minY, middle.frame.minY)
                XCTAssertLessThan(middle.frame.minY, last.frame.minY)
                capture("en-" + mode + "-" + stage)
            }
            check("ready")
            app.buttons.matching(identifier: "Allocate").element(boundBy: 1).tap()
            XCTAssertTrue(app.buttons["Undo allocation"].waitForExistence(timeout: 3))
            XCTAssertEqual(app.buttons.matching(identifier: "Allocate").count, 2)
            check("claimed")
            app.buttons["Undo allocation"].tap()
            XCTAssertTrue(app.buttons["Undo allocation"].waitForNonExistence(timeout: 3))
            check("restored")
        }
    }

    @MainActor
    func testAllHiddenAndRestore() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalVisibility", "-historyOnly", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 7))
        select("In Progress Only", in: app)
        XCTAssertTrue(app.staticTexts["No goals in progress. Turn off In Progress Only to see all goals."].exists)
        capture("en-empty")
        select("In Progress Only", in: app, screenshot: "en-empty-menu")
        XCTAssertTrue(row("Boots", in: app).exists)
        XCTAssertTrue(app.buttons["Allocate"].exists)
    }

    @MainActor
    func testLiveFilterCrossesBothDeadlines() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testLiveGoalFilter", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 7))
        select("In Progress Only", in: app)
        let tent = row("Tent", in: app)
        let trip = row("Trip", in: app)
        XCTAssertTrue(tent.exists && trip.exists)
        let empty = app.staticTexts["No goals in progress. Turn off In Progress Only to see all goals."]
        XCTAssertTrue(empty.waitForExistence(timeout: 20))
        XCTAssertFalse(tent.exists || trip.exists)
        select("In Progress Only", in: app)
        XCTAssertEqual(tent.value as? String, "Ready to allocate 100%")
        XCTAssertTrue((trip.value as? String)?.contains("Completed") == true)
        capture("en-live-restored")
    }

    @MainActor
    func testFilterClaimAndUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-testGoalOrder", "-AppleLanguages", "(en)"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 7))
        select("In Progress Only", in: app)
        XCTAssertFalse(app.buttons["Allocate"].exists)
        XCTAssertTrue(row("Kayak", in: app).wait(for: \.isHittable, toEqual: true, timeout: 4))
        select("In Progress Only", in: app)
        let claim = app.buttons.matching(identifier: "Allocate").element(boundBy: 1)
        XCTAssertTrue(claim.wait(for: \.isHittable, toEqual: true, timeout: 4))
        claim.tap()
        let map = row("Map", in: app)
        let tent = row("Tent", in: app)
        XCTAssertGreaterThan(tent.frame.minY, map.frame.minY)
        XCTAssertTrue(app.buttons["Undo allocation"].exists)
        app.buttons["Undo allocation"].tap()
        XCTAssertGreaterThan(tent.frame.minY, map.frame.minY)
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
        select("Custom", in: app)
        XCTAssertEqual(stage(1).value as? String, "In progress 0%")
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

extension GoalOrderUITests {
    @MainActor
    func testFilteredEmptyAtLargeTextInSpanish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-testGoalVisibility", "-historyOnly",
                               "-AppleLanguages", "(es)", "-AppleLocale", "es_MX",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        XCTAssertTrue(app.buttons["goalOrder"].waitForExistence(timeout: 10))
        select("Solo en curso", in: app)
        let message = app.staticTexts["No hay metas en curso. Desactiva «Solo en curso» para ver todas las metas."]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Sin metas"].exists)
        capture("es-filtered-large")
        select("Solo en curso", in: app)
        XCTAssertTrue(row("Boots", in: app).waitForExistence(timeout: 5))
    }

    @MainActor
    func testFirstAndLastGoal() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-isolatedUI", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let empty = app.staticTexts["No goals yet"]
        XCTAssertTrue(empty.waitForExistence(timeout: 10))
        let list = app.collectionViews.firstMatch
        // The collection view can extend under the home indicator. Its row ends at the panel edge.
        let rowFrame = list.cells.firstMatch.frame
        XCTAssertGreaterThan(rowFrame.height, list.frame.height * 0.85)
        XCTAssertEqual(empty.frame.midX, list.frame.midX, accuracy: 2)
        XCTAssertEqual(empty.frame.midY, rowFrame.midY, accuracy: 2)
        app.buttons["Add Goal"].tap()
        let name = app.textFields["Goal Name"]
        name.tap()
        name.typeText("Bike")
        let amount = app.textFields["Goal amount"]
        amount.tap()
        amount.typeText("500")
        app.buttons["Add"].tap()
        let local = app.alerts.buttons["Keep on This Device"]
        XCTAssertTrue(local.waitForExistence(timeout: 5))
        local.tap()
        let bike = row("Bike", in: app)
        XCTAssertTrue(bike.waitForExistence(timeout: 5))
        XCTAssertFalse(empty.exists)
        bike.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add Goal"].isHittable)
    }
}
