import Foundation
import Testing
@testable import ChatCore

struct BackoffTests {
    @Test func doublesUntilTheCap() {
        let backoff = Backoff(base: .seconds(1), maximum: .seconds(30))

        let delays = (0...7).map { backoff.delay(forAttempt: $0) }

        #expect(delays == [.zero, .seconds(1), .seconds(2), .seconds(4), .seconds(8), .seconds(16), .seconds(30), .seconds(30)])
    }
}

struct WireEventTests {
    let decoder = WireEvent.makeDecoder()

    @Test func decodesMessageFromServer() throws {
        let json = """
        {"type":"message","message":{"id":"6f9619ff-8b86-d011-b42d-00c04fc964ff","conversationID":"general",\
        "senderID":"bob","text":"hi","sentAt":1700000000000,"status":"sent"}}
        """

        let event = try decoder.decode(WireEvent.self, from: Data(json.utf8)).chatEvent

        guard case .message(let message) = event else {
            Issue.record("Expected a message event, got \(String(describing: event))")
            return
        }
        #expect(message.text == "hi")
        #expect(message.sentAt == referenceDate)
    }

    @Test func decodesTypingFromServer() throws {
        let json = #"{"type":"typing","conversationID":"general","userID":"bob","isTyping":true}"#

        let event = try decoder.decode(WireEvent.self, from: Data(json.utf8)).chatEvent

        #expect(event == .typing(conversationID: "general", userID: "bob", isTyping: true))
    }

    @Test func ignoresUnknownEventTypes() throws {
        let event = try decoder.decode(WireEvent.self, from: Data(#"{"type":"presence"}"#.utf8)).chatEvent

        #expect(event == nil)
    }

    @Test func encodedMessageRoundTrips() throws {
        let message = Message(conversationID: "general", senderID: "me", text: "Hello", sentAt: referenceDate)

        let data = try WireEvent.makeEncoder().encode(WireEvent(message: message))
        let decoded = try decoder.decode(WireEvent.self, from: data)

        #expect(decoded.chatEvent == .message(message))
    }
}
