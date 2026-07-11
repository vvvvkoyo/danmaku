import Foundation

/// API 入力の検証エラー。メッセージは HTTP レスポンスにそのまま載せる。
public enum CommentRequestError: Error, Equatable {
    case invalidJSON
    case missingText
    case emptyText
    case textTooLong(limit: Int)
    case invalidColor(String)
    case invalidSizeName(String)
    case sizeOutOfRange(Double)
    case speedOutOfRange(Double)

    public var message: String {
        switch self {
        case .invalidJSON: "body is not valid JSON"
        case .missingText: "\"text\" is required"
        case .emptyText: "\"text\" must not be empty"
        case .textTooLong(let limit): "\"text\" must be at most \(limit) characters"
        case .invalidColor(let raw): "\"color\" must be #RRGGBB, got \"\(raw)\""
        case .invalidSizeName(let raw): "\"size\" must be a number or one of small/medium/large, got \"\(raw)\""
        case .sizeOutOfRange(let raw): "\"size\" must be within \(Int(Comment.fontSizeRange.lowerBound))...\(Int(Comment.fontSizeRange.upperBound)), got \(raw)"
        case .speedOutOfRange(let raw): "\"speed\" must be within \(Comment.speedRange.lowerBound)...\(Comment.speedRange.upperBound), got \(raw)"
        }
    }
}

/// 検証済みのコメント。ここまで来たら描画側は無条件に信用してよい。
public struct Comment: Sendable, Equatable {
    public static let maxTextLength = 200
    public static let fontSizeRange = 8.0...800.0
    public static let speedRange = 0.1...20.0

    /// プリセット名 → pt。旧 API（"small"/"medium"/"large"）との互換用。
    public static let sizePresets: [String: Double] = [
        "small": 24,
        "medium": 40,
        "large": 64,
    ]

    public let text: String
    public let style: CommentStyle

    public init(text: String, style: CommentStyle = .default) {
        self.text = text
        self.style = style
    }

    /// JSON ボディを検証込みでパースする。
    public static func parse(json: Data) -> Result<Comment, CommentRequestError> {
        guard let raw = try? JSONDecoder().decode(RawRequest.self, from: json) else {
            return .failure(.invalidJSON)
        }
        guard let text = raw.text else { return .failure(.missingText) }
        guard !text.isEmpty else { return .failure(.emptyText) }
        guard text.count <= maxTextLength else { return .failure(.textTooLong(limit: maxTextLength)) }

        var color = CommentStyle.RGB.white
        if let rawColor = raw.color {
            guard let parsed = Self.parseHexColor(rawColor) else {
                return .failure(.invalidColor(rawColor))
            }
            color = parsed
        }

        var fontSize = CommentStyle.defaultFontSize
        switch raw.size {
        case .none:
            break
        case .number(let value):
            guard fontSizeRange.contains(value) else {
                return .failure(.sizeOutOfRange(value))
            }
            fontSize = value
        case .name(let name):
            guard let preset = sizePresets[name] else {
                return .failure(.invalidSizeName(name))
            }
            fontSize = preset
        }

        var speed = 1.0
        if let rawSpeed = raw.speed {
            guard speedRange.contains(rawSpeed) else {
                return .failure(.speedOutOfRange(rawSpeed))
            }
            speed = rawSpeed
        }

        return .success(Comment(
            text: text,
            style: CommentStyle(color: color, fontSize: fontSize, speedMultiplier: speed)))
    }

    /// "size" は数値（pt）と文字列（プリセット名）の両方を受ける。
    private enum SizeValue: Decodable {
        case number(Double)
        case name(String)

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Double.self) {
                self = .number(number)
            } else {
                self = .name(try container.decode(String.self))
            }
        }
    }

    private struct RawRequest: Decodable {
        var text: String?
        var color: String?
        var size: SizeValue?
        var speed: Double?
    }

    private static func parseHexColor(_ raw: String) -> CommentStyle.RGB? {
        guard raw.count == 7, raw.hasPrefix("#") else { return nil }
        let hex = raw.dropFirst()
        // UInt32(_:radix:) は先頭の "+" を符号として受けてしまうため、
        // 全桁が ASCII の 16 進数字であることを先に確認する。
        guard hex.allSatisfy({ $0.isHexDigit && $0.isASCII }),
              let value = UInt32(hex, radix: 16) else { return nil }
        return CommentStyle.RGB(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0)
    }
}
