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
    }

    public enum Size: String, Sendable, Equatable, CaseIterable {
        case small
        case medium
        case large

        public var fontSize: Double {
            switch self {
            case .small: 24
            case .medium: 40
            case .large: 64
            }
        }
    }

    public let color: RGB
    public let size: Size
    /// 基準速度（描画側が決める px/sec）に掛ける倍率。
    public let speedMultiplier: Double

    public init(color: RGB = .white, size: Size = .medium, speedMultiplier: Double = 1.0) {
        self.color = color
        self.size = size
        self.speedMultiplier = speedMultiplier
    }

    public static let `default` = CommentStyle()
}
