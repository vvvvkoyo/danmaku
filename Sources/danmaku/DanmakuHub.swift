import AppKit
import DanmakuCore

/// すべての投稿経路（HTTP・入力パレット）が合流する先。
/// 全ディスプレイへのミラー配信と、一時停止時の破棄をここで一元的に行う。
@MainActor
final class DanmakuHub {
    let pauseState = PauseState()

    private let debugTint: Bool
    private var overlays: [(window: OverlayWindow, controller: DanmakuScreenController)] = []

    init(debugTint: Bool) {
        self.debugTint = debugTint
    }

    func post(_ comment: Comment) {
        guard !pauseState.isPaused else { return }
        for overlay in overlays {
            overlay.controller.post(comment)
        }
    }

    /// 現在の画面構成に合わせてオーバーレイを作り直す。
    /// 飛行中のコメントはウィンドウごと消える。画面構成の変更は稀なので、
    /// 引き継ぎの複雑さ（画面間の座標変換）に見合わない。
    func rebuildOverlays() {
        for overlay in overlays {
            overlay.window.orderOut(nil)
        }
        overlays = NSScreen.screens.map { screen in
            let window = OverlayWindow(screen: screen, debugTint: debugTint)
            let controller = DanmakuScreenController(window: window, screen: screen)
            window.orderFrontRegardless()
            return (window, controller)
        }
    }
}
