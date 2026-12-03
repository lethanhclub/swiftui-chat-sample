import Foundation
import Observation

@MainActor
@Observable
public final class ConversationListViewModel {
    public private(set) var conversations: [Conversation] = []
    public private(set) var isLoading = false
    public private(set) var errorMessage: String?
    public private(set) var connection: ConnectionState = .connecting

    @ObservationIgnored public let service: any ChatService
    @ObservationIgnored private var openConversationID: String?

    public init(service: any ChatService) {
        self.service = service
    }

    /// Connects and listens for realtime events until the calling task is cancelled.
    public func start() async {
        let events = await service.events()
        await service.connect()
        for await event in events {
            handle(event)
        }
    }

    public func load() async {
        isLoading = conversations.isEmpty
        defer { isLoading = false }
        do {
            conversations = try await service.conversations().sorted(by: Self.newestFirst)
            errorMessage = nil
        } catch {
            errorMessage = "Could not load conversations."
        }
    }

    /// While a conversation is open, its new messages are not counted as unread.
    public func open(_ conversationID: String) {
        openConversationID = conversationID
        guard let index = conversations.firstIndex(where: { $0.id == conversationID }) else { return }
        conversations[index].unreadCount = 0
    }

    public func close(_ conversationID: String) {
        if openConversationID == conversationID {
            openConversationID = nil
        }
    }

    public func handle(_ event: ChatEvent) {
        switch event {
        case .connection(let state):
            connection = state
        case .message(let message):
            guard let index = conversations.firstIndex(where: { $0.id == message.conversationID }) else { return }
            var conversation = conversations.remove(at: index)
            conversation.lastMessage = message
            let isFromSomeoneElse = message.senderID != service.currentUserID
            if isFromSomeoneElse, message.conversationID != openConversationID {
                conversation.unreadCount += 1
            }
            conversations.insert(conversation, at: 0)
        case .typing:
            break
        }
    }

    private nonisolated static func newestFirst(_ lhs: Conversation, _ rhs: Conversation) -> Bool {
        (lhs.lastMessage?.sentAt ?? .distantPast) > (rhs.lastMessage?.sentAt ?? .distantPast)
    }
}
