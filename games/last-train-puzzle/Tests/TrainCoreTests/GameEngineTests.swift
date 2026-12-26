import XCTest
@testable import TrainCore
final class GameEngineTests: XCTestCase {
    func testInitialSeedIsDeterministic() { XCTAssertEqual(GameEngine(seed: 42).queue, GameEngine(seed: 42).queue); XCTAssertEqual(GameEngine(seed: 0).queue.count, 4) }
    func testCorrectDispatchAndCombo() { var g = GameEngine(seed: 42); XCTAssertEqual(g.dispatch(to: g.next!.destination), .correct(points: 100, combo: 1)); XCTAssertEqual(g.dispatch(to: g.next!.destination), .correct(points: 120, combo: 2)); XCTAssertEqual(g.score,220); XCTAssertEqual(g.queue.count,4); XCTAssertEqual(g.dispatched,2) }
    func testWrongKeepsPassengerAndPenalizes() { var g = GameEngine(seed: 2); _ = g.dispatch(to:g.next!.destination); let p = g.next!; let wrong = Destination.allCases.first { $0 != p.destination }!; XCTAssertEqual(g.dispatch(to:wrong), .wrong); XCTAssertEqual(g.next,p); XCTAssertEqual(g.remaining,28); XCTAssertEqual(g.combo,0); XCTAssertEqual(g.longestCombo,1); XCTAssertEqual(g.mistakes,1) }
    func testClockAndEndNoPoints() { var g = GameEngine(); g.advance(by:29.5); XCTAssertEqual(g.remaining,0.5,accuracy:0.001); g.advance(by:1); XCTAssertTrue(g.isFinished); XCTAssertEqual(g.dispatch(to:g.next!.destination),.ignored); XCTAssertEqual(g.score,0); XCTAssertEqual(g.remaining,0) }
    func testPenaltyCanEndRunAndIsClamped(){var g = GameEngine(); g.advance(by:29); _ = g.dispatch(to:Destination.allCases.first{$0 != g.next!.destination}!); XCTAssertTrue(g.isFinished); XCTAssertEqual(g.remaining,0)}
    func testInvalidElapsedIgnored(){var g = GameEngine();g.advance(by:-1);g.advance(by:.nan);g.advance(by:.infinity);XCTAssertEqual(g.remaining,30)}
    func testQueueProgressAndBonusCap(){var g = GameEngine(seed: 42);for _ in 0..<100 {_ = g.dispatch(to:g.next!.destination)}; XCTAssertEqual(g.queue.count,4);XCTAssertEqual(g.score,19700);XCTAssertEqual(g.longestCombo,100);XCTAssertEqual(g.next?.id,100)}
}
