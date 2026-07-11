import XCTest
import DanmakuCore

/// 静的パス解決の What: ルートは index.html に落ち、配下の通常ファイルは
/// MIME 付きで解決され、ディレクトリ走査の類いはすべて拒否される。
final class StaticPathTests: XCTestCase {
    func testRootServesIndexHtml() {
        XCTAssertEqual(
            StaticPath.resolve("/"),
            StaticPath.Resolution(relativePath: "index.html", contentType: "text/html; charset=utf-8"))
    }

    func testQueryStringIsIgnored() {
        XCTAssertEqual(StaticPath.resolve("/?room=1")?.relativePath, "index.html")
    }

    func testNestedAssetResolvesWithMimeType() {
        let resolution = StaticPath.resolve("/assets/index-DhVJ2PZn.js")
        XCTAssertEqual(resolution?.relativePath, "assets/index-DhVJ2PZn.js")
        XCTAssertEqual(resolution?.contentType, "text/javascript")
    }

    func testUnknownExtensionFallsBackToOctetStream() {
        XCTAssertEqual(StaticPath.resolve("/download.bin")?.contentType, "application/octet-stream")
    }

    func testParentTraversalIsRejected() {
        XCTAssertNil(StaticPath.resolve("/../Package.swift"))
        XCTAssertNil(StaticPath.resolve("/assets/../../etc/passwd"))
    }

    func testEncodedTraversalIsRejected() {
        XCTAssertNil(StaticPath.resolve("/%2e%2e/etc/passwd"))
    }

    func testHiddenFilesAreRejected() {
        XCTAssertNil(StaticPath.resolve("/.env"))
        XCTAssertNil(StaticPath.resolve("/assets/.hidden.js"))
    }

    func testEmptyComponentIsRejected() {
        XCTAssertNil(StaticPath.resolve("//etc/passwd"))
        XCTAssertNil(StaticPath.resolve("/assets/"))
    }

    func testRelativePathWithoutLeadingSlashIsRejected() {
        XCTAssertNil(StaticPath.resolve("assets/index.js"))
    }
}
