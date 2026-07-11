/// 入力パレットのスウォッチに並ぶプリセット色。ニコニコの定番配色に寄せている。
public enum PaletteColor: String, CaseIterable, Sendable {
    case white
    case red
    case pink
    case orange
    case yellow
    case green
    case cyan
    case blue

    public var rgb: CommentStyle.RGB {
        switch self {
        case .white: .white
        case .red: .init(red: 1, green: 0.2, blue: 0.2)
        case .pink: .init(red: 1, green: 0.55, blue: 0.65)
        case .orange: .init(red: 1, green: 0.72, blue: 0.2)
        case .yellow: .init(red: 1, green: 1, blue: 0.3)
        case .green: .init(red: 0.3, green: 1, blue: 0.4)
        case .cyan: .init(red: 0.3, green: 1, blue: 1)
        // 純青 #0000FF は暗い背景でほぼ読めないため少し明るく寄せる。
        case .blue: .init(red: 0.35, green: 0.55, blue: 1)
        }
    }
}
