import CoreGraphics
import XCTest

final class BottomDockUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testKeyboardOpeningAtTrailingEntryInBothModes() {
        let app = XCUIApplication(bundleIdentifier: "app.monologue.mobile")
        app.launch()
        XCTAssertTrue(app.buttons["lab-dock-mode"].waitForExistence(timeout: 40))
        recordScenarios(in: app, mode: "baseline")
        let mode = app.buttons["lab-dock-mode"]
        XCTAssertTrue(waitUntilHittable(mode))
        mode.tap()
        XCTAssertTrue(XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "candidato"), object: mode)
            .wait(timeout: 10))
        recordScenarios(in: app, mode: "candidate")
    }

    private func recordScenarios(in app: XCUIApplication, mode: String) {
        print("BDA_PHASE \(mode) EV-01")
        recordKeyboardOpening(in: app, mode: mode)
        print("BDA_PHASE \(mode) EV-02")
        recordTags(in: app)
        collapse(in: app)
        print("BDA_PHASE \(mode) EV-04")
        recordKeyboardCycles(in: app)
        print("BDA_PHASE \(mode) EV-09")
        recordTabSwitches(in: app)
    }

    private func recordKeyboardOpening(in app: XCUIApplication, mode: String) {
        let timeline = app.scrollViews.firstMatch
        let trailingEntry = app.descendants(matching: .any)["lab-dock-row-26"].firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 10))
        // Keep swiping through to the scroll limit. Existence alone does not imply visibility.
        for _ in 0..<14 {
            timeline.swipeUp(velocity: .fast)
            if trailingEntry.exists && trailingEntry.frame.maxY <= timeline.frame.maxY - 125 {
                break
            }
        }
        // A short final drag settles at the actual content limit in each variant.
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.63))
        let end = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.46, dy: 0.39))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertTrue(trailingEntry.exists)

        let trace = app.buttons["lab-dock-trace"]
        XCTAssertTrue(waitUntilHittable(trace))
        let editor = app.descendants(matching: .any)["Rascunho fictício"].firstMatch
        XCTAssertTrue(waitUntilHittable(editor))
        let closedY = editor.frame.minY
        trace.tap()
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        // Wait for the keyboard's settled editor controls before stopping.
        XCTAssertTrue(waitUntilHittable(app.buttons["lab-dock-collapse"]))
        let rise = closedY - editor.frame.minY
        XCTAssertTrue(rise.isFinite)
        print("BDA_EDITOR_RISE \(mode) \(rise)")
        stopTrace(in: app)
    }

    private func recordTags(in app: XCUIApplication) {
        app.buttons["lab-dock-trace"].tap()
        app.buttons["lab-dock-tags"].tap()
        let search = app.textFields["lab-dock-tag-search"]
        XCTAssertTrue(waitUntilHittable(search))
        search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        app.buttons["lab-dock-close-tags"].tap()
        XCTAssertTrue(XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: search)
            .wait(timeout: 10))
        stopTrace(in: app)
    }

    private func collapse(in app: XCUIApplication) {
        let control = app.buttons["lab-dock-collapse"]
        XCTAssertTrue(waitUntilHittable(control))
        control.tap()
        XCTAssertTrue(XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.keyboards.firstMatch)
            .wait(timeout: 10))
    }

    private func recordKeyboardCycles(in app: XCUIApplication) {
        app.buttons["lab-dock-trace"].tap()
        let editor = app.descendants(matching: .any)["Rascunho fictício"].firstMatch
        for _ in 0..<10 {
            XCTAssertTrue(waitUntilHittable(editor))
            editor.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
            collapse(in: app)
        }
        stopTrace(in: app)
    }

    private func recordTabSwitches(in app: XCUIApplication) {
        app.buttons["lab-dock-trace"].tap()
        let order = ["pages", "letters", "tags", "today"]
        for _ in 0..<5 {
            for tab in order {
                app.descendants(matching: .any)["compasso-tab-\(tab)"].firstMatch.tap()
            }
        }
        let today = app.descendants(matching: .any)["compasso-tab-today"].firstMatch
        XCTAssertTrue(XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: today)
            .wait(timeout: 10))
        stopTrace(in: app)
    }

    private func stopTrace(in app: XCUIApplication) {
        app.buttons["lab-dock-trace"].tap()
        XCTAssertTrue(app.buttons["lab-dock-copy"].waitForExistence(timeout: 10))
    }

    private func waitUntilHittable(_ element: XCUIElement) -> Bool {
        XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
            .wait(timeout: 10)
    }
}

private extension XCTNSPredicateExpectation {
    func wait(timeout: TimeInterval) -> Bool {
        XCTWaiter.wait(for: [self], timeout: timeout) == .completed
    }
}
