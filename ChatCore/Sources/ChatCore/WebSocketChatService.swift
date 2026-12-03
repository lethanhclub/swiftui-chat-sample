import Foundation

/// Talks to the demo server in `server/`: REST for history, a WebSocket for realtime events.
/// Reconnects automatically with exponential backoff.
public actor WebSocketChatService: ChatService {
    public nonisolated let currentUserID: String

    private let baseURL: URL
    private let session: URLSession
    private let backoff: Backoff
    private let broadcaster = EventBroadcaster<ChatEvent>()
    private let encoder = WireEvent.makeEncoder()
    private let decoder = WireEvent.makeDecoder()
    private var socket: URLSessionWebSocketTask?
    private var loop: Task<Void, Never>?

    public init(baseURL: URL, userID: String, session: URLSession = .shared, backoff: Backoff = Backoff()) {
        self.baseURL = baseURL
        self.currentUserID = userID
        self.session = session
        self.backoff = backoff
    }

    public func connect() async {
        guard loop == nil else { return }
        loop = Task { await self.run() }
    }

    public func disconnect() {
        loop?.cancel()
        loop = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
    }

    public func events() async -> AsyncStream<ChatEvent> {
        await broadcaster.stream()
    }

    public func conversations() async throws -> [Conversation] {
        try await get(baseURL.appending(path: "conversations"))
    }

    public func messages(in conversationID: String, before: Date?, limit: Int) async throws -> [Message] {
        var url = baseURL.appending(path: "conversations/\(conversationID)/messages")
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let before {
            let milliseconds = Int64(before.timeIntervalSince1970 * 1000)
            query.append(URLQueryItem(name: "before", value: String(milliseconds)))
        }
        url.append(queryItems: query)
        return try await get(url)
    }

    public func send(_ message: Message) async throws {
        try await write(WireEvent(message: message))
    }

    public func setTyping(_ isTyping: Bool, in conversationID: String) async {
        try? await write(WireEvent(typing: isTyping, conversationID: conversationID, userID: currentUserID))
    }

    // MARK: - Connection loop

    private func run() async {
        var attempt = 0
        while !Task.isCancelled {
            await broadcaster.send(.connection(attempt == 0 ? .connecting : .reconnecting(attempt: attempt)))
            let task = session.webSocketTask(with: webSocketURL)
            socket = task
            task.resume()
            do {
                try await ping(task)
                attempt = 0
                await broadcaster.send(.connection(.connected))
                while !Task.isCancelled {
                    let frame = try await task.receive()
                    await handle(frame)
                }
            } catch {
                task.cancel(with: .goingAway, reason: nil)
                if socket === task { socket = nil }
                guard !Task.isCancelled else { break }
                attempt += 1
                try? await Task.sleep(for: backoff.delay(forAttempt: attempt))
            }
        }
        await broadcaster.send(.connection(.disconnected))
    }

    private func ping(_ task: URLSessionWebSocketTask) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            task.sendPing { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func handle(_ frame: URLSessionWebSocketTask.Message) async {
        let data: Data
        switch frame {
        case .string(let text): data = Data(text.utf8)
        case .data(let raw): data = raw
        @unknown default: return
        }
        guard let wire = try? decoder.decode(WireEvent.self, from: data), let event = wire.chatEvent else {
            return
        }
        await broadcaster.send(event)
    }

    // MARK: - Transport helpers

    private func write(_ event: WireEvent) async throws {
        guard let socket else { throw ChatServiceError.notConnected }
        let data = try encoder.encode(event)
        try await socket.send(.string(String(decoding: data, as: UTF8.self)))
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        let (data, response) = try await session.data(from: url)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(statusCode) else {
            throw ChatServiceError.badResponse(statusCode: statusCode)
        }
        return try decoder.decode(T.self, from: data)
    }

    private var webSocketURL: URL {
        var components = URLComponents(url: baseURL.appending(path: "ws"), resolvingAgainstBaseURL: false)
        components?.scheme = baseURL.scheme == "https" ? "wss" : "ws"
        return components?.url ?? baseURL
    }
}
