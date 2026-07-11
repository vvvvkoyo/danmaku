import AppKit
import DanmakuCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let debugTint: Bool
    private var hub: DanmakuHub!
    private var server: HTTPServer?
    private var menuBar: MenuBarController?
    private var palette: InputPaletteController?
    // HotKey は Unmanaged.passUnretained、monitor はコールバック生存のため、
    // どちらも強参照で持ち続ける必要がある。
    private var hotKey: HotKey?
    private var tapMonitor: ModifierTapMonitor?
    private var rebuildTask: Task<Void, Never>?

    init(debugTint: Bool) {
        self.debugTint = debugTint
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        hub = DanmakuHub(debugTint: debugTint)
        // 画面 0 枚（クラムシェル等）でも起動は続行し、画面が現れたら
        // 通知経由で張り直す。常駐アプリなので「今画面がない」は異常ではない。
        hub.rebuildOverlays()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil)

        startServer()
    }

    @objc private func screenParametersDidChange(_ notification: Notification) {
        // ディスプレイの抜き差しでこの通知はバースト発火するためデバウンスする。
        rebuildTask?.cancel()
        rebuildTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.hub.rebuildOverlays()
        }
    }

    private func startServer() {
        let port = ProcessInfo.processInfo.environment["DANMAKU_PORT"]
            .flatMap(UInt16.init) ?? HTTPServer.defaultPort
        let staticSite = StaticSite.locate()
        if let staticSite {
            FileHandle.standardOutput.write(Data("danmaku: web ui from \(staticSite.root.path)\n".utf8))
        }
        do {
            let server = try HTTPServer(port: port, pauseState: hub.pauseState, staticSite: staticSite) { comment in
                Task { @MainActor [weak self] in
                    self?.hub.post(comment)
                }
            }
            server.start()
            self.server = server

            let palette = InputPaletteController(hub: hub)
            self.palette = palette
            menuBar = MenuBarController(hub: hub, port: port, openPalette: { palette.show() })
            hotKey = HotKey { palette.toggle() }
            tapMonitor = ModifierTapMonitor { palette.toggle() }

            // ホットキーは自動テストから物理的に押せないため、パレットの
            // 表示経路だけを切り離して検証するための開発用フック。
            if ProcessInfo.processInfo.environment["DANMAKU_DEBUG_PALETTE"] != nil {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1))
                    palette.show()
                    try? await Task.sleep(for: .seconds(1))
                    FileHandle.standardError.write(Data("debug: empty \(palette.debugInfo)\n".utf8))
                    palette.debugSetText(String(repeating: "複数行に折り返すぐらい長いテキスト。", count: 5))
                    try? await Task.sleep(for: .milliseconds(300))
                    FileHandle.standardError.write(Data("debug: long \(palette.debugInfo)\n".utf8))
                    palette.debugSetText("")
                    try? await Task.sleep(for: .milliseconds(300))
                    FileHandle.standardError.write(Data("debug: cleared \(palette.debugInfo)\n".utf8))
                }
            }
        } catch {
            FileHandle.standardError.write(Data("danmaku: failed to start HTTP server: \(error)\n".utf8))
            exit(1)
        }
    }
}
