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
        recordKeyboardOpening(in: app)
        XCTAssertTrue(app.buttons["lab-dock-collapse"].waitForExistence(timeout: 10))
        app.buttons["lab-dock-collapse"].tap()
        let mode = app.buttons["lab-dock-mode"]
        XCTAssertTrue(waitUntilHittable(mode))
        mode.tap()
        XCTAssertTrue(XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "candidato"), object: mode)
            .wait(timeout: 10))
        recordKeyboardOpening(in: app)
    }

    private func recordKeyboardOpening(in app: XCUIApplication) {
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
        trace.tap()
        let editor = app.descendants(matching: .any)["Rascunho fictício"].firstMatch
        XCTAssertTrue(waitUntilHittable(editor))
        editor.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        // Wait for the keyboard's settled editor controls before stopping.
        XCTAssertTrue(waitUntilHittable(app.buttons["lab-dock-collapse"]))
        trace.tap()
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
