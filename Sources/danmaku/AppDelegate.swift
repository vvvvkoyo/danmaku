import AppKit
import DanmakuCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let debugTint: Bool
    // 画面 1 枚 = (window, controller) 1 組。マルチディスプレイ対応は
    // NSScreen.screens を回してこの配列に足すだけにしてある。
    private var overlays: [(window: OverlayWindow, controller: DanmakuScreenController)] = []
    private var server: HTTPServer?

    init(debugTint: Bool) {
        self.debugTint = debugTint
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.main else {
            FileHandle.standardError.write(Data("danmaku: no screen available\n".utf8))
            exit(1)
        }

        let window = OverlayWindow(screen: screen, debugTint: debugTint)
        let controller = DanmakuScreenController(window: window, screen: screen)
        overlays.append((window, controller))
        // accessory アプリはキーウィンドウになれないため makeKeyAndOrderFront は使えない。
        window.orderFrontRegardless()

        startServer()
    }

    private func startServer() {
        let port = ProcessInfo.processInfo.environment["DANMAKU_PORT"]
            .flatMap(UInt16.init) ?? HTTPServer.defaultPort
        do {
            let server = try HTTPServer(port: port) { comment in
                Task { @MainActor [weak self] in
                    self?.overlays.first?.controller.post(comment)
                }
            }
            server.start()
            self.server = server
        } catch {
            FileHandle.standardError.write(Data("danmaku: failed to start HTTP server: \(error)\n".utf8))
            exit(1)
        }
    }
}
