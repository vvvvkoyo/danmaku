import AppKit
import ApplicationServices
import DanmakuCore

/// メニューバーの常駐アイコンとメニュー。アプリの操作系はすべてここに集まる。
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let hub: DanmakuHub
    private let serverURL: String
    private let openPalette: () -> Void
    private var pauseItem: NSMenuItem!
    private var accessibilityItem: NSMenuItem!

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
        menu.delegate = self

        pauseItem = NSMenuItem(title: "一時停止", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let paletteItem = NSMenuItem(title: "弾幕入力…", action: #selector(showPalette), keyEquivalent: "d")
        paletteItem.keyEquivalentModifierMask = [.control, .option]
        paletteItem.target = self
        menu.addItem(paletteItem)

        accessibilityItem = NSMenuItem(
            title: "右⌘ 2連打で入力を開く（要許可）…",
            action: #selector(requestAccessibility),
            keyEquivalent: "")
        accessibilityItem.target = self
        menu.addItem(accessibilityItem)

        menu.addItem(.separator())

        let copyItem = NSMenuItem(title: "\(serverURL) をコピー", action: #selector(copyURL), keyEquivalent: "")
        copyItem.target = self
        menu.addItem(copyItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "danmaku を終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // 許可はシステム設定側でいつでも変わりうるので、開くたびに現況を反映する
        accessibilityItem.isHidden = AXIsProcessTrusted()
    }

    @objc private func requestAccessibility() {
        // システムの許可ダイアログ（設定アプリへの誘導つき）を出す。
        // 許可はいつでも取り消せて、未許可でも ⌥⌘D とこのメニューで全機能が使える。
        // キーはリテラル直書き: 定数 kAXTrustedCheckOptionPrompt はグローバル変数で
        // Swift 6 の並行性チェックに通らないため。
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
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
