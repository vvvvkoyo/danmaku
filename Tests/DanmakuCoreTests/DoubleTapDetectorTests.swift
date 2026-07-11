import XCTest
import DanmakuCore

/// 連打判定の What: 間隔内の同一キー2連打だけが発火し、
/// 遅すぎ・別キー・割り込みでは発火せず、3連打で二重発火しない。
final class DoubleTapDetectorTests: XCTestCase {
    private let key: UInt16 = 0x36  // 右⌘

    func testTwoQuickPressesFire() {
        var detector = DoubleTapDetector(maxInterval: 0.4)
        XCTAssertFalse(detector.press(keyCode: key, time: 0))
        XCTAssertTrue(detector.press(keyCode: key, time: 0.3))
    }

    func testSlowSecondPressDoesNotFire() {
        var detector = DoubleTapDetector(maxInterval: 0.4)
        XCTAssertFalse(detector.press(keyCode: key, time: 0))
        XCTAssertFalse(detector.press(keyCode: key, time: 0.5))
        // 遅かった2打目が新しい1打目になる
        XCTAssertTrue(detector.press(keyCode: key, time: 0.7))
    }

    func testDifferentKeyDoesNotFire() {
        var detector = DoubleTapDetector(maxInterval: 0.4)
        XCTAssertFalse(detector.press(keyCode: key, time: 0))
        XCTAssertFalse(detector.press(keyCode: 0x37, time: 0.1))
    }

    func testResetInterruptsSequence() {
        var detector = DoubleTapDetector(maxInterval: 0.4)
        XCTAssertFalse(detector.press(keyCode: key, time: 0))
        detector.reset()
        XCTAssertFalse(detector.press(keyCode: key, time: 0.1))
    }

    func testTriplePressFiresOnlyOnce() {
        var detector = DoubleTapDetector(maxInterval: 0.4)
        XCTAssertFalse(detector.press(keyCode: key, time: 0))
        XCTAssertTrue(detector.press(keyCode: key, time: 0.2))
        XCTAssertFalse(detector.press(keyCode: key, time: 0.4))
    }
}
