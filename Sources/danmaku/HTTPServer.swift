import Foundation
import Network
import DanmakuCore

/// localhost 限定の HTTP サーバ。投稿はパースして Comment としてコールバックに
/// 渡し、それ以外の GET はブラウザ投稿ページの静的ファイルとして配る。
/// すべての I/O を単一の serial queue で処理するため実質シングルスレッド。
final class HTTPServer: @unchecked Sendable {
    static let defaultPort: UInt16 = 25252

    private let listener: NWListener
    private let queue = DispatchQueue(label: "danmaku.http")
    private let pauseState: PauseState
    private let staticSite: StaticSite?
    private let onComment: @Sendable (Comment) -> Void

    init(
        port: UInt16,
        pauseState: PauseState,
        staticSite: StaticSite? = nil,
        onComment: @escaping @Sendable (Comment) -> Void
    ) throws {
        self.pauseState = pauseState
        self.staticSite = staticSite
        let params = NWParameters.tcp
        // 127.0.0.1 への明示バインド。外部インターフェースには決して開かない。
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: "127.0.0.1",
            port: NWEndpoint.Port(rawValue: port)!)
        self.listener = try NWListener(using: params)
        self.onComment = onComment
    }

    func start() {
        listener.stateUpdateHandler = { state in
            switch state {
            case .ready:
                FileHandle.standardOutput.write(Data("danmaku: listening on http://127.0.0.1:\(self.listener.port!.rawValue)\n".utf8))
            case .failed(let error):
                FileHandle.standardError.write(Data("""
                danmaku: failed to bind: \(error)
                Another process may be using the port. Set DANMAKU_PORT to change it.

                """.utf8))
                exit(1)
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            self?.serve(connection)
        }
        listener.start(queue: queue)
    }

    // HTTPRequestParser は値型なので、receive の再帰をまたいで
    // 状態を持ち越すために参照で包む。@unchecked なのは、アクセスが
    // 単一 serial queue（self.queue）上に限られロックが不要なため。
    private final class ParserBox: @unchecked Sendable {
        var parser = HTTPRequestParser()
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveLoop(connection, state: ParserBox())
    }

    private func receiveLoop(_ connection: NWConnection, state: ParserBox) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, isComplete, error in
            guard let self, let data, error == nil else {
                connection.cancel()
                return
            }

            switch state.parser.feed(data) {
            case .needMoreData:
                if isComplete {
                    connection.cancel()
                } else {
                    self.receiveLoop(connection, state: state)
                }
            case .complete(let request):
                self.respond(self.route(request), on: connection)
            case .failed:
                self.respond(.badRequest("malformed HTTP request"), on: connection)
            }
        }
    }

    private func route(_ request: HTTPRequest) -> HTTPResponse {
        switch (request.method, request.path) {
        case ("GET", "/healthz"):
            return .ok
        case ("POST", "/comments"):
            // pause の判定はパースより先。「受け付けていない」ことが支配的な
            // 状態なので、ボディの良し悪しに関わらず 503 を返す。
            guard !pauseState.isPaused else { return .paused }
            switch Comment.parse(json: request.body) {
            case .success(let comment):
                onComment(comment)
                return .ok
            case .failure(let error):
                return .badRequest(error.message)
            }
        case (_, "/healthz"), (_, "/comments"):
            return .methodNotAllowed
        case ("GET", let path):
            return staticSite?.response(for: path) ?? .notFound
        default:
            return .notFound
        }
    }

    private func respond(_ response: HTTPResponse, on connection: NWConnection) {
        connection.send(
            content: response.serialize(),
            completion: .contentProcessed { _ in connection.cancel() })
    }
}
