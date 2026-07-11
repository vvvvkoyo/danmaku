/// スクロールコメントの縦位置（レーン）を割り当てる。
/// 時計を持たない: 時刻は呼び出し側が渡し、同じ入力列には同じ結果を返す。
public struct LaneAllocator: Sendable {
    private struct LastComment {
        var entryTime: Double
        var width: Double
        var speed: Double

        /// 尻尾が右端（画面内）に入り切る時刻。
        func fullyEnteredAt() -> Double {
            entryTime + width / speed
        }

        /// 尻尾が左端を抜けて画面から消える時刻。
        func fullyExitedAt(screenWidth: Double) -> Double {
            entryTime + (screenWidth + width) / speed
        }
    }

    public let laneCount: Int
    public let screenWidth: Double
    private var lanes: [LastComment?]

    public init(laneCount: Int, screenWidth: Double) {
        precondition(laneCount > 0, "laneCount must be positive")
        precondition(screenWidth > 0, "screenWidth must be positive")
        self.laneCount = laneCount
        self.screenWidth = screenWidth
        self.lanes = Array(repeating: nil, count: laneCount)
    }

    /// 幅 width・速度 speed（px/sec）のコメントが時刻 now に右端から出るときの
    /// レーン番号を返す。全レーンが塞がっている場合も拒否せず、
    /// 重なりが最小になるレーンを返す（弾幕は落とすより重ねるほうが楽しい）。
    public mutating func assignLane(width: Double, speed: Double, now: Double) -> Int {
        var rng = SystemRandomNumberGenerator()
        return assignLane(width: width, speed: speed, now: now, using: &rng)
    }

    /// 乱数注入版。テストはこちらを使う。
    /// 空きレーンからは「上から詰める」のではなくランダムに選ぶ。ニコニコ式の
    /// 上詰めは投稿がまばらだと最上段ばかりに固まり、デスクトップ全面という
    /// キャンバスがまるで活きないため。
    public mutating func assignLane<R: RandomNumberGenerator>(
        width: Double, speed: Double, now: Double, using rng: inout R
    ) -> Int {
        var freeLanes: [Int] = []
        var bestLane = 0
        var smallestViolation = Double.infinity

        for lane in 0..<laneCount {
            guard let prev = lanes[lane] else {
                freeLanes.append(lane)
                continue
            }

            // 等速直線運動なので、右端（発射時）と左端（到達時）の2点で
            // 重ならなければ途中でも重ならない。
            let entryViolation = prev.fullyEnteredAt() - now
            let exitViolation = prev.fullyExitedAt(screenWidth: screenWidth) - (now + screenWidth / speed)
            let violation = max(entryViolation, exitViolation)

            if violation <= 0 {
                freeLanes.append(lane)
            } else if violation < smallestViolation {
                smallestViolation = violation
                bestLane = lane
            }
        }

        let lane = freeLanes.randomElement(using: &rng) ?? bestLane
        occupy(lane: lane, width: width, speed: speed, now: now)
        return lane
    }

    private mutating func occupy(lane: Int, width: Double, speed: Double, now: Double) {
        lanes[lane] = LastComment(entryTime: now, width: width, speed: speed)
    }
}
