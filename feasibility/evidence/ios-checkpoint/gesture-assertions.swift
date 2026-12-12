import XCTest

final class OverlayTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "dev.bynolo.feasibility.residenceIos")

    func capture() -> [String: Any] {
        app.buttons["Snapshot"].tap()
        Thread.sleep(forTimeInterval: 0.4)
        let element = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Diagnostic {'")).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5))
        let data = String(element.label.dropFirst("Diagnostic ".count)).data(using: .utf8)!
        return try! JSONSerialization.jsonObject(with: data) as! [String: Any]
    }

    func number(_ snapshot: [String: Any], _ key: String) -> Double {
        (snapshot[key] as! NSNumber).doubleValue
    }

    func samePose(_ a: [String: Any], _ b: [String: Any]) {
        for key in ["x", "y", "z", "yaw", "pitch"] {
            XCTAssertEqual(number(a, key), number(b, key), accuracy: 0.0001, key)
        }
        XCTAssertEqual(number(a, "session"), number(b, "session"))
        XCTAssertEqual(number(b, "loads"), 1)
    }

    func dragViewer(_ state: [String: Any]) {
        let top = number(state, "viewer_top")
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 220, dy: max(top + 110, 180)))
            .press(forDuration: 0.05, thenDragTo:
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 220, dy: max(top + 70, 140))), withVelocity: .slow, thenHoldForDuration: 1)
    }

    func testBoundedQualification() {
        app.launch()
        let forward = app.buttons["Forward"]
        XCTAssertTrue(forward.waitForExistence(timeout: 30))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "enabled == true"), object: forward)], timeout: 30), .completed)
        app.buttons["Embedded"].tap()
        let inactive = capture()
        dragViewer(inactive)
        Thread.sleep(forTimeInterval: 2)
        let scrolled = capture()
        XCTAssertGreaterThan(number(scrolled, "scroll"), number(inactive, "scroll"))
        samePose(inactive, scrolled)
        app.buttons["Explore"].tap()
        let activated = capture()
        samePose(scrolled, activated)
        XCTAssertEqual(number(scrolled, "scroll"), number(activated, "scroll"), accuracy: 0.1)
        dragViewer(activated)
        Thread.sleep(forTimeInterval: 2)
        let explored = capture()
        XCTAssertEqual(number(activated, "scroll"), number(explored, "scroll"), accuracy: 0.1)
        XCTAssertNotEqual(number(activated, "pitch"), number(explored, "pitch"))
        app.buttons["Done exploring"].tap()
        let done = capture()
        samePose(explored, done)
        dragViewer(done)
        Thread.sleep(forTimeInterval: 2)
        let scrollingAgain = capture()
        samePose(done, scrollingAgain)
        XCTAssertGreaterThan(number(scrollingAgain, "scroll"), number(done, "scroll"))
    }
}
