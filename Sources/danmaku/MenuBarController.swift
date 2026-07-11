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

        statusItem.button?.image = NSImage(
            systemSymbolName: "text.bubble",
            accessibilityDescription: "danmaku")
        statusItem.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        pauseItem = NSMenuItem(title: "一時停止", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let paletteItem = NSMenuItem(title: "弾幕入力…", action: #selector(showPalette), keyEquivalent: "d")
        paletteItem.keyEquivalentModifierMask = [.option, .command]
        paletteItem.target = self
        menu.addItem(paletteItem)

        menu.addItem(.separator())

        let copyItem = NSMenuItem(title: "\(serverURL) をコピー", action: #selector(copyURL), keyEquivalent: "")
        copyItem.target = self
        menu.addItem(copyItem)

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

    @objc private func copyURL() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(serverURL, forType: .string)
    }
}
