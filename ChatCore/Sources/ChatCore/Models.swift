import Foundation

public struct Message: Identifiable, Hashable, Codable, Sendable {
    public enum Status: String, Codable, Sendable {
        case sending
        case sent
        case failed
    }

    public let id: UUID
    public let conversationID: String
    public let senderID: String
    public let text: String
    public let sentAt: Date
    public var status: Status

    public init(
        id: UUID = UUID(),
        conversationID: String,
        senderID: String,
        text: String,
        sentAt: Date,
        status: Status = .sent
    ) {
        self.id = id
        self.conversationID = conversationID
        self.senderID = senderID
        self.text = text
        self.sentAt = sentAt
        self.status = status
    }
}

public struct Conversation: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public var lastMessage: Message?
    public var unreadCount: Int

    public init(id: String, title: String, lastMessage: Message? = nil, unreadCount: Int = 0) {
        self.id = id
        self.title = title
        self.lastMessage = lastMessage
        self.unreadCount = unreadCount
    }
}

public enum ConnectionState: Equatable, Sendable {
    case connecting
    case connected
    case reconnecting(attempt: Int)
    case disconnected
}

/// Everything a chat service can push to the app.
public enum ChatEvent: Equatable, Sendable {
    case message(Message)
    case typing(conversationID: String, userID: String, isTyping: Bool)
    case connection(ConnectionState)
}
