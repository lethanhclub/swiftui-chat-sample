import Foundation

/// JSON frame exchanged with the demo server over the WebSocket.
struct WireEvent: Codable, Equatable {
    var type: String
    var message: Message?
    var conversationID: String?
    var userID: String?
    var isTyping: Bool?

    init(message: Message) {
        type = "message"
        self.message = message
    }

    init(typing isTyping: Bool, conversationID: String, userID: String) {
        type = "typing"
        self.conversationID = conversationID
        self.userID = userID
        self.isTyping = isTyping
    }

    var chatEvent: ChatEvent? {
        switch type {
        case "message":
            return message.map(ChatEvent.message)
        case "typing":
            guard let conversationID, let userID, let isTyping else { return nil }
            return .typing(conversationID: conversationID, userID: userID, isTyping: isTyping)
        default:
            return nil
        }
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }
}
