import Foundation

/// バイト列を逐次受け取り、HTTP/1.1 リクエスト 1 件を組み立てるパーサ。
/// TCP は任意の位置で分断されるので、feed は「未完」を返せる必要がある。
/// keep-alive は扱わない（1 接続 1 リクエストで閉じる前提）。
public struct HTTPRequestParser: Sendable {
    public static let maxHeaderBytes = 8 * 1024
    public static let maxBodyBytes = 64 * 1024

    public enum ParseError: Error, Equatable {
        case malformedRequestLine
        case malformedHeader
        case headerTooLarge
        case bodyTooLarge
        case invalidContentLength
    }

    public enum ParseResult: Equatable {
        case needMoreData
        case complete(HTTPRequest)
        case failed(ParseError)
    }

    private var buffer = Data()
    private var head: (method: String, path: String, headers: [String: String], bodyLength: Int)?

    public init() {}

    /// 受信データを追加し、リクエストが完成したかを返す。
    /// complete / failed を返した後の feed の結果は未定義（接続を閉じる前提）。
    public mutating func feed(_ data: Data) -> ParseResult {
        buffer.append(data)

        if head == nil {
            switch parseHead() {
            case .success(true): break
            case .success(false): return .needMoreData
            case .failure(let error): return .failed(error)
            }
        }

        guard let head else { return .needMoreData }
        guard buffer.count >= head.bodyLength else { return .needMoreData }

        let body = buffer.prefix(head.bodyLength)
        return .complete(HTTPRequest(
            method: head.method,
            path: head.path,
            headers: head.headers,
            body: Data(body)))
    }

    /// ヘッダ終端（空行）まで揃っていればパースして true。
    private mutating func parseHead() -> Result<Bool, ParseError> {
        let separator = Data("\r\n\r\n".utf8)
        guard let headerEnd = buffer.range(of: separator) else {
            guard buffer.count <= Self.maxHeaderBytes else {
                return .failure(.headerTooLarge)
            }
            return .success(false)
        }
        guard headerEnd.upperBound - buffer.startIndex <= Self.maxHeaderBytes else {
            return .failure(.headerTooLarge)
        }

        let headData = buffer.subdata(in: buffer.startIndex..<headerEnd.lowerBound)
        // HTTP のヘッダ部は仕様上 ASCII の範囲なので latin-1 で無条件にデコードできる。
        // utf8 だと不正バイトで nil になり分岐が増えるだけで得るものがない。
        guard let headText = String(data: headData, encoding: .isoLatin1) else {
            return .failure(.malformedRequestLine)
        }

        var lines = headText.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst()
        let parts = requestLine.split(separator: " ")
        guard parts.count == 3, parts[2].hasPrefix("HTTP/") else {
            return .failure(.malformedRequestLine)
        }
        let method = String(parts[0])
        let path = String(parts[1])

        var headers: [String: String] = [:]
        for line in lines where !line.isEmpty {
            guard let colon = line.firstIndex(of: ":") else {
                return .failure(.malformedHeader)
            }
            let name = line[..<colon].lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            headers[name] = value
        }

        var bodyLength = 0
        if let rawLength = headers["content-length"] {
            guard let length = Int(rawLength), length >= 0 else {
                return .failure(.invalidContentLength)
            }
            guard length <= Self.maxBodyBytes else {
                return .failure(.bodyTooLarge)
            }
            bodyLength = length
        }

        head = (method, path, headers, bodyLength)
        buffer.removeSubrange(buffer.startIndex..<headerEnd.upperBound)
        return .success(true)
    }
}
