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
    func testExpiredSelectionClearsAtBoarding() throws {
        let app=XCUIApplication();app.launch()
        let start=app.buttons["start-game"];XCTAssertTrue(start.waitForExistence(timeout:5));start.tap()
        let passenger=app.descendants(matching:.any)["rider-0"].firstMatch
        XCTAssertTrue(passenger.waitForExistence(timeout:2));passenger.tap()
        XCTAssertTrue(passenger.waitForNonExistence(timeout:14))
        app.buttons["train-0"].tap()
        XCTAssertTrue(app.staticTexts["先に乗客をタップ！"].exists)
    }
    func testDragBackThenResumeAndGuide() throws {
        let app=XCUIApplication();app.launchArguments=["--ui-test"];app.launch()
        let start=app.buttons["start-game"];XCTAssertTrue(start.waitForExistence(timeout:5));start.tap()
        let passenger=app.descendants(matching:.any)["rider-0"].firstMatch
        let body=app.descendants(matching:.any)["body-0"].firstMatch
        XCTAssertTrue(passenger.waitForExistence(timeout:2));XCTAssertTrue(body.exists)
        Thread.sleep(forTimeInterval:2.0)
        let other=app.descendants(matching:.any)["body-1"].firstMatch
        XCTAssertTrue(other.waitForExistence(timeout:2));let otherBefore=other.frame
        let before=body.frame
        let bubbleBefore=passenger.frame
        let grabX=bubbleBefore.minX+bubbleBefore.width*0.25
        let drop=app.coordinate(withNormalizedOffset:CGVector(dx:0.72,dy:0.84))
        passenger.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.40)).press(forDuration:0.7,thenDragTo:drop)
        XCTAssertTrue(passenger.exists)
        let after=body.frame
        XCTAssertGreaterThan(after.midX,before.midX+20)
        XCTAssertGreaterThan(after.midY,before.midY+12)
        // Off-center touch retains the initial offset (allow simulator polling/resume motion).
        let wantedX=before.midX+app.frame.minX+app.frame.width*0.72-grabX
        XCTAssertLessThan(abs(after.midX-wantedX),36)
        XCTAssertTrue(other.exists)
        XCTAssertLessThanOrEqual(other.frame.midY,otherBefore.midY+2)
        XCTAssertLessThan(hypot(other.frame.midX-otherBefore.midX,other.frame.midY-otherBefore.midY),125)
        XCTAssertTrue(app.staticTexts["ここから再出発！"].exists)
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="station-drop-back";shot.lifetime = .keepAlways;add(shot)
        Thread.sleep(forTimeInterval:1.0)
        XCTAssertTrue(passenger.exists)
        XCTAssertLessThan(body.frame.midY,after.midY)
        // A floor drop preserves the selected rider so a route can be chosen without chasing the moving bubble.
        XCTAssertEqual(passenger.value as? String,"選択中")
        passenger.tap()
        XCTAssertEqual(passenger.value as? String,"選択中","Retapping must not select an overlapping rider")
        let train=app.buttons["train-1"]
        XCTAssertTrue(train.label.contains("埼京線"))
        XCTAssertTrue(train.label.contains("池袋"))
        train.tap()
        let score=app.staticTexts["score"]
        expectation(for:NSPredicate(format:"label != %@", "0"),evaluatedWith:score)
        waitForExpectations(timeout:2)
        XCTAssertGreaterThan(Int(score.label.replacingOccurrences(of:",",with:"")) ?? 0,0)
        XCTAssertTrue(passenger.waitForNonExistence(timeout:2))
        XCTAssertTrue(app.staticTexts["救出 1人"].exists)
        let guided=XCTAttachment(screenshot:app.screenshot());guided.name="station-drop-guided";guided.lifetime = .keepAlways;add(guided)
    }
    func testColorHintShowsAllViableRoutes() throws {
        let app=XCUIApplication();app.launch();let start=app.buttons["start-game"]
        XCTAssertTrue(start.waitForExistence(timeout:5));start.tap()
        let rider=app.descendants(matching:.any)["rider-0"].firstMatch
        XCTAssertTrue(rider.waitForExistence(timeout:2))
        let predicate=NSPredicate(format:"label CONTAINS %@ AND label CONTAINS %@","Aホーム","Bホーム")
        expectation(for:predicate,evaluatedWith:rider);waitForExpectations(timeout:10)
        let shot=XCTAttachment(screenshot:app.screenshot());shot.name="station-color-hint";shot.lifetime = .keepAlways;add(shot)
    }
}
