import AppKit
import DanmakuCore

/// メニューバーの常駐アイコンとメニュー。アプリの操作系はすべてここに集まる。
@MainActor
final class MenuBarController: NSObject {
    private let statusItem: NSStatusItem
    private let hub: DanmakuHub
    private let serverURL: String
    private let openPalette: () -> Void
    private var pauseItem: NSMenuItem!

    init(hub: DanmakuHub, port: UInt16, openPalette: @escaping () -> Void) {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.hub = hub
        self.serverURL = "http://127.0.0.1:\(port)"
        self.openPalette = openPalette
        super.init()

        statusItem.button?.image = Self.makeStatusIcon()
        statusItem.menu = buildMenu()
    }

    /// 長さをずらした 3 本の流線。右から左に流れる弾幕を表す。
    /// テンプレート画像なので、メニューバーの明暗に自動で追従する。
    private static func makeStatusIcon() -> NSImage {
        let bars: [(x: CGFloat, y: CGFloat, width: CGFloat)] = [
            (4.5, 12.5, 10),
            (1.5, 7.5, 12),
            (6.5, 2.5, 8),
        ]
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for bar in bars {
                NSBezierPath(
                    roundedRect: NSRect(x: bar.x, y: bar.y, width: bar.width, height: 3),
                    xRadius: 1.5,
                    yRadius: 1.5
                ).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "danmaku"
        return image
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let paletteItem = NSMenuItem(title: "弾幕入力…", action: #selector(showPalette), keyEquivalent: "d")
        paletteItem.keyEquivalentModifierMask = [.control, .option]
        paletteItem.target = self
        menu.addItem(paletteItem)

        pauseItem = NSMenuItem(title: "一時停止", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        menu.addItem(.separator())

        let openWebItem = NSMenuItem(title: "ブラウザで開く", action: #selector(openInBrowser), keyEquivalent: "")
        openWebItem.target = self
        menu.addItem(openWebItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "danmaku を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        return menu
    }

    @objc private func togglePause() {
        let paused = hub.pauseState.toggle()
        pauseItem.state = paused ? .on : .off
    }

    @objc private func showPalette() {
        openPalette()
    }

    @objc private func openInBrowser() {
        if let url = URL(string: serverURL) {
            NSWorkspace.shared.open(url)
        }
    }
}
