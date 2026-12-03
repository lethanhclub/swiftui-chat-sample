import Foundation

/// In-memory backend for demo mode and previews.
///
/// - Every message you send gets a reply after a short "typing…" pause.
/// - A message containing the word "fail" fails on the first try, so Retry can be tested.
/// - "Mobile Team" has 75 messages, enough to test paging.
public actor MockChatService: ChatService {
    public nonisolated let currentUserID = "me"

    private struct Contact: Sendable {
        let id: String
        let title: String
        let unreadCount: Int
    }

    private static let replies = [
        "Sounds good 👍",
        "Let me check and get back to you.",
        "Can you send a screenshot?",
        "Nice, shipping it today.",
        "Haha, true.",
    ]

    private let broadcaster = EventBroadcaster<ChatEvent>()
    private let latency: Duration
    private let contacts: [Contact]
    private var threads: [String: [Message]]
    private var failedOnce: Set<UUID> = []
    private var replyIndex = 0

    public init(latency: Duration = .milliseconds(400), now: Date = .now) {
        self.latency = latency
        contacts = [
            Contact(id: "alex", title: "Alex Nguyen", unreadCount: 0),
            Contact(id: "team", title: "Mobile Team", unreadCount: 3),
            Contact(id: "design", title: "Design Review", unreadCount: 0),
        ]
        threads = Self.seedThreads(now: now)
    }

    public func connect() async {
        await broadcaster.send(.connection(.connected))
    }

    public func events() async -> AsyncStream<ChatEvent> {
        await broadcaster.stream()
    }

    public func conversations() async throws -> [Conversation] {
        try await Task.sleep(for: latency)
        return contacts.map { contact in
            Conversation(
                id: contact.id,
                title: contact.title,
                lastMessage: threads[contact.id]?.last,
                unreadCount: contact.unreadCount
            )
        }
    }

    public func messages(in conversationID: String, before: Date?, limit: Int) async throws -> [Message] {
        try await Task.sleep(for: latency)
        let all = threads[conversationID] ?? []
        let older = before.map { date in all.filter { $0.sentAt < date } } ?? all
        return Array(older.suffix(limit))
    }

    public func send(_ message: Message) async throws {
        try await Task.sleep(for: latency)
        if message.text.localizedCaseInsensitiveContains("fail"), !failedOnce.contains(message.id) {
            failedOnce.insert(message.id)
            throw ChatServiceError.sendFailed
        }
        var sent = message
        sent.status = .sent
        threads[message.conversationID, default: []].append(sent)
        // Echo it back like a real server would, then reply.
        await broadcaster.send(.message(sent))
        Task { await self.reply(in: message.conversationID) }
    }

    public func setTyping(_ isTyping: Bool, in conversationID: String) async {}

    private func reply(in conversationID: String) async {
        let botID = conversationID
        await broadcaster.send(.typing(conversationID: conversationID, userID: botID, isTyping: true))
        try? await Task.sleep(for: .seconds(1.5))
        await broadcaster.send(.typing(conversationID: conversationID, userID: botID, isTyping: false))

        let text = Self.replies[replyIndex % Self.replies.count]
        replyIndex += 1
        let message = Message(conversationID: conversationID, senderID: botID, text: text, sentAt: .now)
        threads[conversationID, default: []].append(message)
        await broadcaster.send(.message(message))
    }

    private static func seedThreads(now: Date) -> [String: [Message]] {
        func message(_ conversationID: String, _ senderID: String, _ text: String, minutesAgo: Double) -> Message {
            Message(
                conversationID: conversationID,
                senderID: senderID,
                text: text,
                sentAt: now.addingTimeInterval(-minutesAgo * 60)
            )
        }

        let team = (1...75).map { number in
            message(
                "team",
                number.isMultiple(of: 3) ? "me" : "team",
                "Standup note #\(number)",
                minutesAgo: Double(76 - number) * 5
            )
        }

        return [
            "alex": [
                message("alex", "alex", "Hey! Did the new build go out?", minutesAgo: 60),
                message("alex", "me", "Yes, it's on TestFlight now.", minutesAgo: 58),
                message("alex", "alex", "Great, I'll test it this afternoon.", minutesAgo: 55),
            ],
            "team": team,
            "design": [
                message("design", "design", "Uploaded the new onboarding screens.", minutesAgo: 60 * 24),
            ],
        ]
    }
}
