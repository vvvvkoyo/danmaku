import Foundation
import DanmakuCore

/// ブラウザ投稿ページ（Web/dist のビルド成果物）の静的ファイル配信。
/// パスの解決と拒否は StaticPath（Core の純関数）に任せ、ここは読み出しだけ。
struct StaticSite: Sendable {
    let root: URL

    /// 優先順: 環境変数（開発時にビルド済み dist を直接指すため）→ .app 同梱の
    /// Resources/web。どちらも無ければ Web UI なしの API 専用として動く。
    static func locate(environment: [String: String] = ProcessInfo.processInfo.environment) -> StaticSite? {
        if let override = environment["DANMAKU_WEB_ROOT"] {
            return StaticSite(root: URL(fileURLWithPath: override, isDirectory: true))
        }
        if let resources = Bundle.main.resourceURL {
            let bundled = resources.appendingPathComponent("web", isDirectory: true)
            if FileManager.default.fileExists(atPath: bundled.path) {
                return StaticSite(root: bundled)
            }
        }
        return nil
    }

    func response(for requestPath: String) -> HTTPResponse? {
        guard let resolution = StaticPath.resolve(requestPath),
              let data = try? Data(contentsOf: root.appendingPathComponent(resolution.relativePath))
        else { return nil }
        return HTTPResponse(status: 200, contentType: resolution.contentType, body: data)
    }
}
