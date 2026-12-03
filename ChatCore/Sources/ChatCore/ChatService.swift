import Foundation

/// The only thing view models know about the backend.
public protocol ChatService: Sendable {
    var currentUserID: String { get }

    /// Starts the realtime connection. Safe to call more than once.
    func connect() async

    /// A new stream of realtime events. Each caller gets its own stream.
    func events() async -> AsyncStream<ChatEvent>

    func conversations() async throws -> [Conversation]

    /// Up to `limit` messages older than `before`, oldest first.
    func messages(in conversationID: String, before: Date?, limit: Int) async throws -> [Message]

    func send(_ message: Message) async throws

    func setTyping(_ isTyping: Bool, in conversationID: String) async
}

public enum ChatServiceError: Error, Equatable {
    case notConnected
    case badResponse(statusCode: Int)
    case sendFailed
}
