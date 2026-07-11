import XCTest
import DanmakuCore

/// API 入力検証の What: text だけあればデフォルトスタイルに解決され、
/// オプションは検証つきで反映され、壊れた値は理由つきで拒否される。
final class CommentRequestTests: XCTestCase {
    func testTextOnlyResolvesToDefaultStyle() throws {
        let comment = try Comment.parse(json: Data(#"{"text":"こんにちは"}"#.utf8)).get()
        XCTAssertEqual(comment.text, "こんにちは")
        XCTAssertEqual(comment.style, .default)
        XCTAssertEqual(comment.style.color, .white)
        XCTAssertEqual(comment.style.size, .medium)
        XCTAssertEqual(comment.style.speedMultiplier, 1.0)
    }

    func testAllOptionsAreResolved() throws {
        let json = ##"{"text":"hi","color":"#FF0080","size":"large","speed":2.5}"##
        let comment = try Comment.parse(json: Data(json.utf8)).get()
        XCTAssertEqual(comment.style.color, CommentStyle.RGB(red: 1, green: 0, blue: 128.0 / 255.0))
        XCTAssertEqual(comment.style.size, .large)
        XCTAssertEqual(comment.style.speedMultiplier, 2.5)
    }

    func testSizeNamesMapToFontSizes() {
        XCTAssertEqual(CommentStyle.Size.small.fontSize, 24)
        XCTAssertEqual(CommentStyle.Size.medium.fontSize, 40)
        XCTAssertEqual(CommentStyle.Size.large.fontSize, 64)
    }

    func testMissingTextIsRejected() {
        XCTAssertEqual(Comment.parse(json: Data("{}".utf8)), .failure(.missingText))
    }

    func testEmptyTextIsRejected() {
        XCTAssertEqual(Comment.parse(json: Data(#"{"text":""}"#.utf8)), .failure(.emptyText))
    }

    func testTooLongTextIsRejected() {
        let long = String(repeating: "あ", count: Comment.maxTextLength + 1)
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"\#(long)"}"#.utf8)),
            .failure(.textTooLong(limit: Comment.maxTextLength)))
    }

    func testMaxLengthTextIsAccepted() {
        let text = String(repeating: "a", count: Comment.maxTextLength)
        XCTAssertNoThrow(try Comment.parse(json: Data(#"{"text":"\#(text)"}"#.utf8)).get())
    }

    func testInvalidColorFormatsAreRejected() {
        for bad in ["FF0000", "#F00", "#GGGGGG", "red", "#FF00001"] {
            XCTAssertEqual(
                Comment.parse(json: Data(#"{"text":"x","color":"\#(bad)"}"#.utf8)),
                .failure(.invalidColor(bad)),
                "should reject color \(bad)")
        }
    }

    func testUnknownSizeIsRejected() {
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","size":"huge"}"#.utf8)),
            .failure(.invalidSize("huge")))
    }

    func testSpeedOutsideRangeIsRejected() {
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","speed":0.05}"#.utf8)),
            .failure(.speedOutOfRange(0.05)))
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","speed":11}"#.utf8)),
            .failure(.speedOutOfRange(11)))
    }

    func testInvalidJSONIsRejected() {
        XCTAssertEqual(Comment.parse(json: Data("not json".utf8)), .failure(.invalidJSON))
    }
}
