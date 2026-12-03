import Foundation
@testable import ChatCore

actor FakeChatService: ChatService {
    nonisolated let currentUserID = "me"

    private let history: [Message]
    private let conversationList: [Conversation]
    private var failSends = false
    private(set) var sent: [Message] = []
    private(set) var typingUpdates: [Bool] = []

    init(history: [Message] = [], conversations: [Conversation] = []) {
        self.history = history
        self.conversationList = conversations
    }

    func setFailSends(_ value: Bool) {
        failSends = value
    }

    func connect() async {}

    func events() async -> AsyncStream<ChatEvent> {
        AsyncStream { $0.finish() }
    }

    func conversations() async throws -> [Conversation] {
        conversationList
    }

    func messages(in conversationID: String, before: Date?, limit: Int) async throws -> [Message] {
        let older = before.map { date in history.filter { $0.sentAt < date } } ?? history
        return Array(older.suffix(limit))
    }

    func send(_ message: Message) async throws {
        if failSends { throw ChatServiceError.sendFailed }
        sent.append(message)
    }

    func setTyping(_ isTyping: Bool, in conversationID: String) async {
        typingUpdates.append(isTyping)
    }
}

let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

/// `count` messages one minute apart, texts "Message 1" … "Message N".
func makeHistory(count: Int, conversationID: String = "c1") -> [Message] {
    (1...count).map { number in
        Message(
            conversationID: conversationID,
            senderID: "alex",
            text: "Message \(number)",
            sentAt: referenceDate.addingTimeInterval(Double(number) * 60)
        )
    }
}
