import os

/// 弾幕全体の一時停止フラグ。
/// UI（MainActor）と HTTP サーバの serial queue の両方から読み書きするため、
/// actor ではなくロックで守る（actor だと HTTP 側の同期的なルーティングから
/// 読めず、レスポンス生成が非同期に汚染される）。
public final class PauseState: Sendable {
    private let paused = OSAllocatedUnfairLock(initialState: false)

    public init() {}

    public var isPaused: Bool {
        paused.withLock { $0 }
    }

    /// 反転して、反転後の値を返す（メニューのチェック状態の更新用）。
    @discardableResult
    public func toggle() -> Bool {
        paused.withLock {
            $0.toggle()
            return $0
        }
    }
}
