import XCTest
import DanmakuCore

/// プリセット色の What: 全色が有効な RGB 値を持ち、white はスタイルの
/// デフォルト色と同一（パレット初期状態 = API 省略時、のずれを防ぐ）。
final class PaletteColorTests: XCTestCase {
    func testAllPresetsHaveComponentsWithinRange() {
        for color in PaletteColor.allCases {
            let rgb = color.rgb
            for (name, value) in [("red", rgb.red), ("green", rgb.green), ("blue", rgb.blue)] {
                XCTAssertTrue((0...1).contains(value), "\(color).\(name) = \(value)")
            }
        }
    }

    func testWhiteMatchesStyleDefault() {
        XCTAssertEqual(PaletteColor.white.rgb, CommentStyle.RGB.white)
        XCTAssertEqual(PaletteColor.white.rgb, CommentStyle.default.color)
    }
}
