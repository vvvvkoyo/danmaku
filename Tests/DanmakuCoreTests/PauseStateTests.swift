import XCTest
import DanmakuCore

/// 一時停止フラグの What: 初期状態は動作中で、toggle のたびに反転し、
/// 反転後の値がそのまま返る。
final class PauseStateTests: XCTestCase {
    func testStartsUnpaused() {
        XCTAssertFalse(PauseState().isPaused)
    }

    func testToggleFlipsAndReturnsNewValue() {
        let state = PauseState()
        XCTAssertTrue(state.toggle())
        XCTAssertTrue(state.isPaused)
        XCTAssertFalse(state.toggle())
        XCTAssertFalse(state.isPaused)
    }
}
