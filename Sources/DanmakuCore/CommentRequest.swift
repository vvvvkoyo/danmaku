import Foundation

/// API 入力の検証エラー。メッセージは HTTP レスポンスにそのまま載せる。
public enum CommentRequestError: Error, Equatable {
    case invalidJSON
    case missingText
    case emptyText
    case textTooLong(limit: Int)
    case invalidColor(String)
    case invalidSize(String)
    case speedOutOfRange(Double)

    public var message: String {
        switch self {
        case .invalidJSON: "body is not valid JSON"
        case .missingText: "\"text\" is required"
        case .emptyText: "\"text\" must not be empty"
        case .textTooLong(let limit): "\"text\" must be at most \(limit) characters"
        case .invalidColor(let raw): "\"color\" must be #RRGGBB, got \"\(raw)\""
        case .invalidSize(let raw): "\"size\" must be one of small/medium/large, got \"\(raw)\""
        case .speedOutOfRange(let raw): "\"speed\" must be within 0.1...10, got \(raw)"
        }
    }
}

/// 検証済みのコメント。ここまで来たら描画側は無条件に信用してよい。
public struct Comment: Sendable, Equatable {
    public static let maxTextLength = 200
    public static let speedRange = 0.1...10.0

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

        var size = CommentStyle.Size.medium
        if let rawSize = raw.size {
            guard let parsed = CommentStyle.Size(rawValue: rawSize) else {
                return .failure(.invalidSize(rawSize))
            }
            size = parsed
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
            style: CommentStyle(color: color, size: size, speedMultiplier: speed)))
    }

    private struct RawRequest: Decodable {
        var text: String?
        var color: String?
        var size: String?
        var speed: Double?
    }

    private static func parseHexColor(_ raw: String) -> CommentStyle.RGB? {
        guard raw.count == 7, raw.hasPrefix("#") else { return nil }
        let hex = raw.dropFirst()
        guard let value = UInt32(hex, radix: 16) else { return nil }
        return CommentStyle.RGB(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0)
    }
}
