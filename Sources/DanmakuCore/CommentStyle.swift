/// 描画側がそのまま使える、解決済みのコメントスタイル。
public struct CommentStyle: Sendable, Equatable {
    /// RGB 各成分 0.0〜1.0。AppKit 非依存にするため NSColor は使わない。
    public struct RGB: Sendable, Equatable {
        public let red: Double
        public let green: Double
        public let blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        public static let white = RGB(red: 1, green: 1, blue: 1)

        /// ITU-R BT.601 の相対輝度。0.0（黒）〜1.0（白）。
        public var luminance: Double {
            0.299 * red + 0.587 * green + 0.114 * blue
        }
    }

    public static let defaultFontSize = 40.0

    public let color: RGB
    /// フォントサイズ（pt）。プリセット名からの変換は CommentRequest 側が担う。
    public let fontSize: Double
    /// 基準速度（描画側が決める px/sec）に掛ける倍率。
    public let speedMultiplier: Double

    public init(color: RGB = .white, fontSize: Double = Self.defaultFontSize, speedMultiplier: Double = 1.0) {
        self.color = color
        self.fontSize = fontSize
        self.speedMultiplier = speedMultiplier
    }

    public static let `default` = CommentStyle()
}
