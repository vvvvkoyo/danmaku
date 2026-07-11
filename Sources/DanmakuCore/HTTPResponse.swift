import Foundation

/// JSON ボディ付きの HTTP レスポンス。ワイヤ形式への直列化まで担当する。
public struct HTTPResponse: Sendable, Equatable {
    public let status: Int
    public let jsonBody: String

    public init(status: Int, jsonBody: String) {
        self.status = status
        self.jsonBody = jsonBody
    }

    public static let ok = HTTPResponse(status: 200, jsonBody: #"{"ok":true}"#)
    public static let notFound = HTTPResponse(status: 404, jsonBody: #"{"ok":false,"error":"not found"}"#)
    public static let methodNotAllowed = HTTPResponse(status: 405, jsonBody: #"{"ok":false,"error":"method not allowed"}"#)
    /// 一時停止中の投稿への応答。黙って 200 で捨てると外部スクリプトに嘘を
    /// つくことになるため、「一時的に受け付けない」を表す 503 を使う。
    public static let paused = HTTPResponse(status: 503, jsonBody: #"{"ok":false,"error":"paused"}"#)

    public static func badRequest(_ message: String) -> HTTPResponse {
        // メッセージは自前のエラー文言のみ（ユーザ入力をそのまま含む場合がある）なので
        // JSON エスケープだけ通しておく。
        let escaped = message
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return HTTPResponse(status: 400, jsonBody: #"{"ok":false,"error":"\#(escaped)"}"#)
    }

    public func serialize() -> Data {
        let bodyData = Data(jsonBody.utf8)
        let reason = Self.reasonPhrases[status] ?? "Unknown"
        let head = """
        HTTP/1.1 \(status) \(reason)\r
        Content-Type: application/json\r
        Content-Length: \(bodyData.count)\r
        Connection: close\r
        \r

        """
        return Data(head.utf8) + bodyData
    }

    private static let reasonPhrases: [Int: String] = [
        200: "OK",
        400: "Bad Request",
        404: "Not Found",
        405: "Method Not Allowed",
        503: "Service Unavailable",
    ]
}
