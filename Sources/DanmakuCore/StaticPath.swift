import Foundation

/// GET のリクエストパスを配信ファイルの相対パスへ解決する。
/// ファイル I/O を持たない純関数にして、走査の拒否判定と MIME 判定を
/// テストできるようにしている。実際の読み出しは app 側（StaticSite）の仕事。
public enum StaticPath {
    public struct Resolution: Sendable, Equatable {
        public let relativePath: String
        public let contentType: String

        public init(relativePath: String, contentType: String) {
            self.relativePath = relativePath
            self.contentType = contentType
        }
    }

    /// 許可文字のホワイトリスト方式。パーセントデコードは行わないため、
    /// "%2e%2e" のようなエンコード済み走査も「% が不許可文字」としてそのまま弾ける。
    private static let allowedInComponent = CharacterSet.alphanumerics
        .union(CharacterSet(charactersIn: "._-"))

    public static func resolve(_ requestPath: String) -> Resolution? {
        let path = String(requestPath.prefix(while: { $0 != "?" && $0 != "#" }))
        guard path.hasPrefix("/") else { return nil }

        let relativePath = path == "/" ? "index.html" : String(path.dropFirst())
        for component in relativePath.split(separator: "/", omittingEmptySubsequences: false) {
            guard !component.isEmpty,
                  !component.hasPrefix("."),
                  component.unicodeScalars.allSatisfy(allowedInComponent.contains)
            else { return nil }
        }

        let ext = (relativePath as NSString).pathExtension.lowercased()
        return Resolution(
            relativePath: relativePath,
            contentType: mimeTypes[ext] ?? "application/octet-stream")
    }

    private static let mimeTypes: [String: String] = [
        "html": "text/html; charset=utf-8",
        "js": "text/javascript",
        "mjs": "text/javascript",
        "css": "text/css",
        "svg": "image/svg+xml",
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "gif": "image/gif",
        "ico": "image/x-icon",
        "json": "application/json",
        "map": "application/json",
        "txt": "text/plain; charset=utf-8",
        "woff": "font/woff",
        "woff2": "font/woff2",
        "webmanifest": "application/manifest+json",
        "wasm": "application/wasm",
    ]
}
