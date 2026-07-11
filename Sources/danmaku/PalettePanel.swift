import AppKit

/// Spotlight 型の入力パネル。.nonactivatingPanel なのでアプリを
/// アクティブにせず（= 前面アプリのフォーカスを奪わず）キー入力を受けられる。
final class PalettePanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false)

        isFloatingPanel = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // オーバーレイと同レベル。パレットの上もコメントが流れるのが弾幕らしい。
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    // borderless ウィンドウはデフォルトでキーになれないため明示する。
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
