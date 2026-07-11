import XCTest
import DanmakuCore

/// Contract/ の What: valid/ のボディは受理され、invalid/ のボディは拒否される。
/// 同じフィクスチャを Web クライアント（Web/src/lib/comment.test.ts）も読むことで、
/// サーバとブラウザ側の事前検証の解釈がズレたらどちらかのテストが落ちる。
final class ContractFixtureTests: XCTestCase {
    private static let contractDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // Tests/DanmakuCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // リポジトリルート
        .appendingPathComponent("Contract")

    private func fixtures(_ kind: String) throws -> [(name: String, body: Data)] {
        let dir = Self.contractDir.appendingPathComponent(kind)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".json") }
            .sorted()
        XCTAssertFalse(names.isEmpty, "no fixtures in \(dir.path)")
        return try names.map { ($0, try Data(contentsOf: dir.appendingPathComponent($0))) }
    }

    func testValidFixturesAreAccepted() throws {
        for (name, body) in try fixtures("valid") {
            if case .failure(let error) = Comment.parse(json: body) {
                XCTFail("\(name) should be accepted, got: \(error.message)")
            }
        }
    }

    func testInvalidFixturesAreRejected() throws {
        for (name, body) in try fixtures("invalid") {
            if case .success = Comment.parse(json: body) {
                XCTFail("\(name) should be rejected")
            }
        }
    }
}
