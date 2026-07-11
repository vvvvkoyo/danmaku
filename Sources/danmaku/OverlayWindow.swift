import AppKit

/// 画面全体を覆う、透明・クリック透過のオーバーレイウィンドウ。
final class OverlayWindow: NSWindow {
    init(screen: NSScreen, debugTint: Bool) {
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false)

        isOpaque = false
        // NSWindow のデフォルト（close で自己解放）のままだと、画面再構成での
        // 作り直し時に ARC とのダブルリリースでクラッシュする。
        isReleasedWhenClosed = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        // .statusBar だと一部のシステム UI に隠れるため .screenSaver まで上げる。
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]

        contentView!.wantsLayer = true
        if debugTint {
            // ウィンドウの存在とクリック透過を目視確認するための検証用。通常起動では完全透明。
            contentView!.layer!.backgroundColor = NSColor.systemPink.withAlphaComponent(0.15).cgColor
        }
    }
}
