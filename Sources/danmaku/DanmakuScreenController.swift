import AppKit
import QuartzCore
import DanmakuCore

/// 1 画面ぶんの弾幕を管理する: コメントを受け取り、レーンを決めて発射する。
@MainActor
final class DanmakuScreenController {
    /// speed=1.0 のコメントの移動速度（ポイント/秒）。
    static let baseSpeed: Double = 240

    private let hostLayer: CALayer
    private let screenSize: CGSize
    private let scale: CGFloat
    private let laneHeight: CGFloat
    private var allocator: LaneAllocator

    init(window: OverlayWindow, screen: NSScreen) {
        self.hostLayer = window.contentView!.layer!
        self.screenSize = screen.frame.size
        self.scale = screen.backingScaleFactor

        // レーンの高さは medium 基準で固定する。large のコメントは隣のレーンに
        // 縦がはみ出しうるが、弾幕はそれくらい賑やかでいい（レーンごとの可変高は
        // アロケータを複雑にする割に見た目の益がない）。
        self.laneHeight = CommentStyle.Size.medium.fontSize * 1.4
        let usableHeight = screenSize.height * 0.9
        let laneCount = max(1, Int(usableHeight / laneHeight))
        self.allocator = LaneAllocator(laneCount: laneCount, screenWidth: screenSize.width)
    }

    func post(_ comment: Comment) {
        guard let (layer, size) = CommentLayerFactory.make(comment: comment, scale: scale) else {
            return
        }

        let speed = Self.baseSpeed * comment.style.speedMultiplier
        let lane = allocator.assignLane(
            width: size.width,
            speed: speed,
            now: CACurrentMediaTime())

        // CALayer の座標系は左下原点なので、レーン 0（画面最上段）ほど y が大きい。
        let topMargin = screenSize.height * 0.05
        let laneCenterY = screenSize.height - topMargin - (CGFloat(lane) + 0.5) * laneHeight

        let fromX = screenSize.width + size.width / 2
        let toX = -size.width / 2

        // モデル値は最初から終点に置く。アニメーション終了後の一瞬に
        // 始点へ戻って見えるフラッシュを防ぐため。
        layer.position = CGPoint(x: toX, y: laneCenterY)
        hostLayer.addSublayer(layer)

        let animation = CABasicAnimation(keyPath: "position.x")
        animation.fromValue = fromX
        animation.toValue = toX
        animation.duration = (screenSize.width + size.width) / speed
        animation.timingFunction = CAMediaTimingFunction(name: .linear)

        CATransaction.begin()
        CATransaction.setCompletionBlock {
            layer.removeFromSuperlayer()
        }
        layer.add(animation, forKey: "fly")
        CATransaction.commit()
    }
}
