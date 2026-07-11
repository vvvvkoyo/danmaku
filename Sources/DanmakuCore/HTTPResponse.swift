import Foundation

/// HTTP レスポンス。ワイヤ形式への直列化まで担当する。
public struct HTTPResponse: Sendable, Equatable {
    public let status: Int
    public let contentType: String
    public let body: Data

    public init(status: Int, contentType: String, body: Data) {
        self.status = status
        self.contentType = contentType
        self.body = body
    }

    /// API 応答用の JSON ショートハンド。静的ファイル配信は上の指定付き init を使う。
    public init(status: Int, jsonBody: String) {
        self.init(status: status, contentType: "application/json", body: Data(jsonBody.utf8))
    }

    public static let ok = HTTPResponse(status: 200, jsonBody: #"{"ok":true}"#)
    public static let notFound = HTTPResponse(status: 404, jsonBody: #"{"ok":false,"error":"not found"}"#)
    public static let methodNotAllowed = HTTPResponse(status: 405, jsonBody: #"{"ok":false,"error":"method not allowed"}"#)
    /// 一時停止中の投稿への応答。黙って 200 で捨てると外部スクリプトに嘘を
    /// つくことになるため、「一時的に受け付けない」を表す 503 を使う。
    public static let paused = HTTPResponse(status: 503, jsonBody: #"{"ok":false,"error":"paused"}"#)

    public static func badRequest(_ message: String) -> HTTPResponse {
        // メッセージにはユーザ入力がそのまま含まれる場合があるため、JSON 文字列
        // リテラルとして必須のエスケープ（\ " と制御文字）をすべて通す。
        var escaped = ""
        for scalar in message.unicodeScalars {
            switch scalar {
            case "\\": escaped += #"\\"#
            case "\"": escaped += #"\""#
            case let c where c.value < 0x20:
                escaped += String(format: #"\u%04x"#, c.value)
            default:
                escaped.unicodeScalars.append(scalar)
            }
        }
        return HTTPResponse(status: 400, jsonBody: #"{"ok":false,"error":"\#(escaped)"}"#)
    }

    public func serialize() -> Data {
        let reason = Self.reasonPhrases[status] ?? "Unknown"
        let head = """
        HTTP/1.1 \(status) \(reason)\r
        Content-Type: \(contentType)\r
        Content-Length: \(body.count)\r
        Connection: close\r
        \r

        """
        return Data(head.utf8) + body
    }

    private static let reasonPhrases: [Int: String] = [
        200: "OK",
        400: "Bad Request",
        404: "Not Found",
        405: "Method Not Allowed",
        503: "Service Unavailable",
    ]
}
