import XCTest
import DanmakuCore

/// レーン割当の What: 同時に流れるコメント同士は重ならないレーンに置かれ、
/// 空いたレーンは上から再利用され、満杯でも必ずどこかのレーンが返る。
final class LaneAllocatorTests: XCTestCase {
    private let screenWidth = 1000.0

    func testFirstCommentGoesToLaneZero() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 0), 0)
    }

    func testCommentArrivingBeforePreviousFullyEnteredGoesToNextLane() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        // 幅 200 / 速度 100 → 尻尾が画面に入り切るのは t=2
        _ = allocator.assignLane(width: 200, speed: 100, now: 0)
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 1), 1)
    }

    func testCommentArrivingAfterPreviousFullyEnteredReusesLaneZero() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        _ = allocator.assignLane(width: 200, speed: 100, now: 0)
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 3), 0)
    }

    func testFasterCommentThatWouldOvertakeGoesToAnotherLane() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        // 遅いコメント: 左端到達 t=10、完全退出 t=12
        _ = allocator.assignLane(width: 200, speed: 100, now: 0)
        // 速いコメント (t=3 発射, 速度 400): 左端到達 t=5.5 → 前のコメントを画面内で追い抜く
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 400, now: 3), 1)
    }

    func testFasterCommentJoinsLaneWhenSlowOneIsFarEnoughAhead() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        // 遅いコメント: 完全退出 t=12
        _ = allocator.assignLane(width: 200, speed: 100, now: 0)
        // 速いコメント (t=10 発射, 速度 400): 左端到達 t=12.5 → 追いつかない
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 400, now: 10), 0)
    }

    func testAllLanesBusyStillReturnsSomeLane() {
        var allocator = LaneAllocator(laneCount: 2, screenWidth: screenWidth)
        _ = allocator.assignLane(width: 500, speed: 10, now: 0)
        _ = allocator.assignLane(width: 500, speed: 10, now: 0)
        let lane = allocator.assignLane(width: 500, speed: 10, now: 0)
        XCTAssertTrue((0..<2).contains(lane))
    }

    func testSameInputSequenceProducesSameLanes() {
        let inputs: [(width: Double, speed: Double, now: Double)] = [
            (200, 100, 0), (300, 150, 0.5), (100, 400, 1), (250, 100, 1.5), (500, 50, 2),
        ]
        var first = LaneAllocator(laneCount: 3, screenWidth: screenWidth)
        var second = LaneAllocator(laneCount: 3, screenWidth: screenWidth)
        let firstLanes = inputs.map { first.assignLane(width: $0.width, speed: $0.speed, now: $0.now) }
        let secondLanes = inputs.map { second.assignLane(width: $0.width, speed: $0.speed, now: $0.now) }
        XCTAssertEqual(firstLanes, secondLanes)
    }
}
