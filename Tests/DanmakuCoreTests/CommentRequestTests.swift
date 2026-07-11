import XCTest
import DanmakuCore

/// API 入力検証の What: text だけあればデフォルトスタイルに解決され、
/// サイズは数値 pt でもプリセット名でも指定でき、壊れた値は理由つきで拒否される。
final class CommentRequestTests: XCTestCase {
    func testTextOnlyResolvesToDefaultStyle() throws {
        let comment = try Comment.parse(json: Data(#"{"text":"こんにちは"}"#.utf8)).get()
        XCTAssertEqual(comment.text, "こんにちは")
        XCTAssertEqual(comment.style, .default)
        XCTAssertEqual(comment.style.color, .white)
        XCTAssertEqual(comment.style.fontSize, 40)
        XCTAssertEqual(comment.style.speedMultiplier, 1.0)
    }

    func testAllOptionsAreResolved() throws {
        let json = ##"{"text":"hi","color":"#FF0080","size":120,"speed":2.5}"##
        let comment = try Comment.parse(json: Data(json.utf8)).get()
        XCTAssertEqual(comment.style.color, CommentStyle.RGB(red: 1, green: 0, blue: 128.0 / 255.0))
        XCTAssertEqual(comment.style.fontSize, 120)
        XCTAssertEqual(comment.style.speedMultiplier, 2.5)
    }

    func testPresetSizeNamesMapToFontSizes() throws {
        for (name, points) in [("small", 24.0), ("medium", 40.0), ("large", 64.0)] {
            let comment = try Comment.parse(json: Data(#"{"text":"x","size":"\#(name)"}"#.utf8)).get()
            XCTAssertEqual(comment.style.fontSize, points, "preset \(name)")
        }
    }

    func testNumericSizeBoundsAreAccepted() throws {
        let smallest = try Comment.parse(json: Data(#"{"text":"x","size":8}"#.utf8)).get()
        XCTAssertEqual(smallest.style.fontSize, 8)
        let largest = try Comment.parse(json: Data(#"{"text":"x","size":800}"#.utf8)).get()
        XCTAssertEqual(largest.style.fontSize, 800)
    }

    func testNumericSizeOutsideRangeIsRejected() {
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","size":7.9}"#.utf8)),
            .failure(.sizeOutOfRange(7.9)))
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","size":801}"#.utf8)),
            .failure(.sizeOutOfRange(801)))
    }

    func testUnknownSizeNameIsRejected() {
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","size":"huge"}"#.utf8)),
            .failure(.invalidSizeName("huge")))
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
        // "#+12345" は UInt32(_:radix:) が "+" を符号として読める罠ケース。
        for bad in ["FF0000", "#F00", "#GGGGGG", "red", "#FF00001", "#+12345"] {
            XCTAssertEqual(
                Comment.parse(json: Data(#"{"text":"x","color":"\#(bad)"}"#.utf8)),
                .failure(.invalidColor(bad)),
                "should reject color \(bad)")
        }
    }

    func testSpeedOutsideRangeIsRejected() {
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","speed":0.05}"#.utf8)),
            .failure(.speedOutOfRange(0.05)))
        XCTAssertEqual(
            Comment.parse(json: Data(#"{"text":"x","speed":21}"#.utf8)),
            .failure(.speedOutOfRange(21)))
    }

    func testSpeedBoundsAreAccepted() throws {
        let slowest = try Comment.parse(json: Data(#"{"text":"x","speed":0.1}"#.utf8)).get()
        XCTAssertEqual(slowest.style.speedMultiplier, 0.1)
        let fastest = try Comment.parse(json: Data(#"{"text":"x","speed":20}"#.utf8)).get()
        XCTAssertEqual(fastest.style.speedMultiplier, 20)
    }

    func testInvalidJSONIsRejected() {
        XCTAssertEqual(Comment.parse(json: Data("not json".utf8)), .failure(.invalidJSON))
    }
}
