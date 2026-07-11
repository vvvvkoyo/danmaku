import XCTest
import DanmakuCore

/// パーサの What: 分断されて届くバイト列からリクエスト 1 件を正しく復元し、
/// 壊れた入力・過大な入力は拒否する。
final class HTTPRequestParserTests: XCTestCase {
    func testParsesMethodPathHeadersAndBody() {
        var parser = HTTPRequestParser()
        let raw = "POST /comments HTTP/1.1\r\nHost: localhost\r\nContent-Length: 5\r\n\r\nhello"

        let result = parser.feed(Data(raw.utf8))

        guard case .complete(let request) = result else {
            return XCTFail("expected .complete, got \(result)")
        }
        XCTAssertEqual(request.method, "POST")
        XCTAssertEqual(request.path, "/comments")
        XCTAssertEqual(request.headers["host"], "localhost")
        XCTAssertEqual(request.headers["content-length"], "5")
        XCTAssertEqual(request.body, Data("hello".utf8))
    }

    func testReturnsNeedMoreDataUntilBodyArrivesAcrossChunks() {
        var parser = HTTPRequestParser()

        XCTAssertEqual(parser.feed(Data("POST /comments HTT".utf8)), .needMoreData)
        XCTAssertEqual(parser.feed(Data("P/1.1\r\nContent-Length: 10\r\n\r\nhel".utf8)), .needMoreData)

        let result = parser.feed(Data("lo world".utf8))
        guard case .complete(let request) = result else {
            return XCTFail("expected .complete, got \(result)")
        }
        XCTAssertEqual(request.body, Data("hello worl".utf8).prefix(10))
    }

    func testPostWithoutContentLengthCompletesWithEmptyBody() {
        var parser = HTTPRequestParser()
        let result = parser.feed(Data("POST /comments HTTP/1.1\r\nHost: localhost\r\n\r\n".utf8))

        guard case .complete(let request) = result else {
            return XCTFail("expected .complete, got \(result)")
        }
        XCTAssertEqual(request.body, Data())
    }

    func testGetRequestCompletesWithoutBody() {
        var parser = HTTPRequestParser()
        let result = parser.feed(Data("GET /healthz HTTP/1.1\r\n\r\n".utf8))

        guard case .complete(let request) = result else {
            return XCTFail("expected .complete, got \(result)")
        }
        XCTAssertEqual(request.method, "GET")
        XCTAssertEqual(request.path, "/healthz")
    }

    func testMalformedRequestLineFails() {
        var parser = HTTPRequestParser()
        let result = parser.feed(Data("NONSENSE\r\n\r\n".utf8))
        XCTAssertEqual(result, .failed(.malformedRequestLine))
    }

    func testHeaderExceedingLimitFails() {
        var parser = HTTPRequestParser()
        let huge = "GET / HTTP/1.1\r\nX-Junk: " + String(repeating: "a", count: HTTPRequestParser.maxHeaderBytes)
        let result = parser.feed(Data(huge.utf8))
        XCTAssertEqual(result, .failed(.headerTooLarge))
    }

    func testBodyExceedingLimitFails() {
        var parser = HTTPRequestParser()
        let raw = "POST /comments HTTP/1.1\r\nContent-Length: \(HTTPRequestParser.maxBodyBytes + 1)\r\n\r\n"
        XCTAssertEqual(parser.feed(Data(raw.utf8)), .failed(.bodyTooLarge))
    }

    func testNegativeContentLengthFails() {
        var parser = HTTPRequestParser()
        let raw = "POST /comments HTTP/1.1\r\nContent-Length: -1\r\n\r\n"
        XCTAssertEqual(parser.feed(Data(raw.utf8)), .failed(.invalidContentLength))
    }
}
