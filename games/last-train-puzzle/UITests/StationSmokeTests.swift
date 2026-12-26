import XCTest

/// Native simulator smoke test: actual view interaction, not a model-only assertion.
final class StationSmokeTests: XCTestCase {
    func testGuidePassengerAndScore() throws {
        let app=XCUIApplication(); app.launch()
        let start=app.buttons["start-game"]
        XCTAssertTrue(start.waitForExistence(timeout:5)); start.tap()
        let rider=app.descendants(matching:.any)["rider-0"].firstMatch
        XCTAssertTrue(rider.waitForExistence(timeout:3));rider.tap()
        let route=app.buttons["train-1"] // Saikyo also serves Ikebukuro.
        XCTAssertTrue(route.exists);route.tap()
        let score=app.staticTexts["score"]
        XCTAssertTrue(score.waitForExistence(timeout:2)); XCTAssertGreaterThan(Int(score.label.replacingOccurrences(of:",",with:"")) ?? 0,0)
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="station-running";shot.lifetime = .keepAlways;add(shot)
    }
    func testDragFinishAndRestart() throws {
        let app=XCUIApplication();app.launch()
        let start=app.buttons["start-game"];XCTAssertTrue(start.waitForExistence(timeout:5));start.tap()
        let rider=app.descendants(matching:.any)["rider-0"].firstMatch
        XCTAssertTrue(rider.waitForExistence(timeout:2))
        let route=app.buttons["train-1"];XCTAssertTrue(route.exists)
        rider.press(forDuration:0.15,thenDragTo:route)
        let score=app.staticTexts["score"];XCTAssertGreaterThan(Int(score.label.replacingOccurrences(of:",",with:"")) ?? 0,0)
        XCTAssertTrue(start.waitForExistence(timeout:35))
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="station-finished";shot.lifetime = .keepAlways;add(shot)
        start.tap();XCTAssertTrue(score.waitForExistence(timeout:2));XCTAssertEqual(score.label,"0")
    }
    func testExpiredSelectionClearsAtSimultaneousBoarding() throws {
        let app=XCUIApplication();app.launch()
        let start=app.buttons["start-game"];XCTAssertTrue(start.waitForExistence(timeout:5));start.tap()
        let passenger=app.descendants(matching:.any)["rider-0"].firstMatch
        XCTAssertTrue(passenger.waitForExistence(timeout:2));passenger.tap()
        XCTAssertTrue(passenger.waitForNonExistence(timeout:8))
        app.buttons["train-0"].tap()
        XCTAssertTrue(app.staticTexts["先に乗客をタップ！"].exists)
    }
}
