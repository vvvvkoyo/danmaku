/// 「同一キーの2連打」を判定するステートマシン。
/// 時計を持たない: イベントの時刻は呼び出し側が渡す（テスト可能にするため）。
public struct DoubleTapDetector: Sendable {
    public let maxInterval: Double

    private var lastKeyCode: UInt16?
    private var lastTime: Double?

    public init(maxInterval: Double = 0.4) {
        self.maxInterval = maxInterval
    }

    /// 対象キーの押下を報告する。2連打が成立したら true。
    /// 成立後は状態をリセットする（3連打目は新しい1打目として数える。
    /// リセットしないと連打しっぱなしで毎打発火してうるさい）。
    public mutating func press(keyCode: UInt16, time: Double) -> Bool {
        if lastKeyCode == keyCode, let lastTime, time - lastTime <= maxInterval {
            reset()
            return true
        }
        lastKeyCode = keyCode
        lastTime = time
        return false
    }

    /// 別のキー入力などが挟まったら連打は不成立として仕切り直す。
    public mutating func reset() {
        lastKeyCode = nil
        lastTime = nil
    }
}
