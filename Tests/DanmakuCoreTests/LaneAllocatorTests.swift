import XCTest
import DanmakuCore

/// レーン割当の What: 同時に流れるコメント同士は重ならないレーンに置かれ、
/// 空きレーンの中からはランダムに散らばり、満杯でも必ずどこかのレーンが返る。
final class LaneAllocatorTests: XCTestCase {
    private let screenWidth = 1000.0

    /// 再現可能なテストのための決定的乱数（雑な LCG で十分）。
    private struct SeededRNG: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    func testFirstCommentGetsAValidLane() {
        var allocator = LaneAllocator(laneCount: 5, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        let lane = allocator.assignLane(width: 200, speed: 100, now: 0, using: &rng)
        XCTAssertTrue((0..<5).contains(lane))
    }

    func testCommentArrivingBeforePreviousFullyEnteredAvoidsThatLane() {
        // レーン2つなら「前のコメントのいないほう」に必ず入る
        var allocator = LaneAllocator(laneCount: 2, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        // 幅 200 / 速度 100 → 尻尾が画面に入り切るのは t=2
        let first = allocator.assignLane(width: 200, speed: 100, now: 0, using: &rng)
        let second = allocator.assignLane(width: 200, speed: 100, now: 1, using: &rng)
        XCTAssertNotEqual(first, second)
    }

    func testLaneBecomesReusableAfterPreviousFullyEntered() {
        // レーン1つだけにすれば「再利用できた」ことが一意に観測できる
        var allocator = LaneAllocator(laneCount: 1, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 0, using: &rng), 0)
        // t=3 は入り切った後（t=2）。空きレーン扱いなので違反なく 0 に入る
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 3, using: &rng), 0)
    }

    func testFasterCommentThatWouldOvertakeAvoidsThatLane() {
        var allocator = LaneAllocator(laneCount: 2, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        // 遅いコメント: 左端到達 t=10、完全退出 t=12
        let slow = allocator.assignLane(width: 200, speed: 100, now: 0, using: &rng)
        // 速いコメント (t=3 発射, 速度 400): 左端到達 t=5.5 → 画面内で追い抜くので別レーン
        let fast = allocator.assignLane(width: 200, speed: 400, now: 3, using: &rng)
        XCTAssertNotEqual(slow, fast)
    }

    func testFasterCommentMayJoinLaneWhenSlowOneIsFarEnoughAhead() {
        var allocator = LaneAllocator(laneCount: 1, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        // 遅いコメント: 完全退出 t=12
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 100, now: 0, using: &rng), 0)
        // 速いコメント (t=10 発射, 速度 400): 左端到達 t=12.5 → 追いつかないので同じレーンに入れる
        XCTAssertEqual(allocator.assignLane(width: 200, speed: 400, now: 10, using: &rng), 0)
    }

    func testFreeLanesAreSpreadNotTopPacked() {
        // 十分間隔をあけた投稿（毎回ほぼ全レーンが空き）が最上段に固まらない
        var allocator = LaneAllocator(laneCount: 10, screenWidth: screenWidth)
        var rng = SeededRNG(state: 42)
        var used = Set<Int>()
        for i in 0..<20 {
            used.insert(allocator.assignLane(width: 100, speed: 100, now: Double(i) * 100, using: &rng))
        }
        XCTAssertGreaterThan(used.count, 3, "20回の投稿がレーン \(used) にしか入っていない")
    }

    func testAllLanesBusyStillReturnsSomeLane() {
        var allocator = LaneAllocator(laneCount: 2, screenWidth: screenWidth)
        var rng = SeededRNG(state: 1)
        _ = allocator.assignLane(width: 500, speed: 10, now: 0, using: &rng)
        _ = allocator.assignLane(width: 500, speed: 10, now: 0, using: &rng)
        let lane = allocator.assignLane(width: 500, speed: 10, now: 0, using: &rng)
        XCTAssertTrue((0..<2).contains(lane))
    }

    func testSameInputsAndSeedProduceSameLanes() {
        let inputs: [(width: Double, speed: Double, now: Double)] = [
            (200, 100, 0), (300, 150, 0.5), (100, 400, 1), (250, 100, 1.5), (500, 50, 2),
        ]
        var first = LaneAllocator(laneCount: 3, screenWidth: screenWidth)
        var second = LaneAllocator(laneCount: 3, screenWidth: screenWidth)
        var rngA = SeededRNG(state: 7)
        var rngB = SeededRNG(state: 7)
        let lanesA = inputs.map { first.assignLane(width: $0.width, speed: $0.speed, now: $0.now, using: &rngA) }
        let lanesB = inputs.map { second.assignLane(width: $0.width, speed: $0.speed, now: $0.now, using: &rngB) }
        XCTAssertEqual(lanesA, lanesB)
    }
}
