import XCTest
import DanmakuCore

/// レスポンス直列化の What: ステータスライン・Content-Length・JSON ボディが
/// HTTP/1.1 のワイヤ形式として正しく並ぶ。
final class HTTPResponseTests: XCTestCase {
    func testOkSerializesWithStatusLineHeadersAndBody() {
        let wire = String(data: HTTPResponse.ok.serialize(), encoding: .utf8)!

        XCTAssertTrue(wire.hasPrefix("HTTP/1.1 200 OK\r\n"))
        XCTAssertTrue(wire.contains("Content-Type: application/json\r\n"))
        XCTAssertTrue(wire.contains("Content-Length: 11\r\n"))
        XCTAssertTrue(wire.contains("Connection: close\r\n"))
        XCTAssertTrue(wire.hasSuffix("\r\n\r\n{\"ok\":true}"))
    }

    func testBadRequestCarriesErrorMessage() {
        let wire = String(data: HTTPResponse.badRequest("\"text\" is required").serialize(), encoding: .utf8)!

        XCTAssertTrue(wire.hasPrefix("HTTP/1.1 400 Bad Request\r\n"))
        XCTAssertTrue(wire.hasSuffix(#"{"ok":false,"error":"\"text\" is required"}"#))
    }

    func testPausedSerializesAs503() {
        let wire = String(data: HTTPResponse.paused.serialize(), encoding: .utf8)!
        XCTAssertTrue(wire.hasPrefix("HTTP/1.1 503 Service Unavailable\r\n"))
        XCTAssertTrue(wire.hasSuffix(#"{"ok":false,"error":"paused"}"#))
    }

    func testBodyIsValidJSON() throws {
        let response = HTTPResponse.badRequest(#"quote " and backslash \ inside"#)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: response.body) as? [String: Any])
        XCTAssertEqual(json["ok"] as? Bool, false)
        XCTAssertEqual(json["error"] as? String, #"quote " and backslash \ inside"#)
    }

    func testControlCharactersInMessageAreEscaped() throws {
        // ユーザ入力（例: color に改行）がエラー文言へ埋め込まれてもボディは
        // 正しい JSON のまま。
        let message = "line\nbreak\ttab\u{0}null"
        let response = HTTPResponse.badRequest(message)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: response.body) as? [String: Any])
        XCTAssertEqual(json["error"] as? String, message)
    }

    func testContentLengthMatchesBodyByteCount() {
        // 日本語などマルチバイトでも Content-Length はバイト数で数える。
        let response = HTTPResponse(status: 200, jsonBody: #"{"msg":"あ"}"#)
        let wire = String(data: response.serialize(), encoding: .utf8)!
        XCTAssertTrue(wire.contains("Content-Length: \(response.body.count)\r\n"))
    }

    func testStaticContentCarriesItsOwnContentType() {
        let response = HTTPResponse(
            status: 200, contentType: "text/html; charset=utf-8", body: Data("<html></html>".utf8))
        let wire = String(data: response.serialize(), encoding: .utf8)!
        XCTAssertTrue(wire.contains("Content-Type: text/html; charset=utf-8\r\n"))
        XCTAssertTrue(wire.hasSuffix("<html></html>"))
    }
}
