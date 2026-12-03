import Foundation
import Testing
@testable import ChatCore

@MainActor
struct ChatViewModelTests {
    let conversation = Conversation(id: "c1", title: "Alex")

    func makeViewModel(_ service: FakeChatService, pageSize: Int = 20) -> ChatViewModel {
        ChatViewModel(conversation: conversation, service: service, pageSize: pageSize, typingTimeout: .seconds(60))
    }

    @Test func loadsLatestPageFirst() async {
        let viewModel = makeViewModel(FakeChatService(history: makeHistory(count: 50)))

        await viewModel.loadInitial()

        #expect(viewModel.messages.count == 20)
        #expect(viewModel.messages.first?.text == "Message 31")
        #expect(viewModel.messages.last?.text == "Message 50")
        #expect(viewModel.hasMoreHistory)
    }

    @Test func loadsOlderPagesUntilHistoryEnds() async {
        let viewModel = makeViewModel(FakeChatService(history: makeHistory(count: 50)))

        await viewModel.loadInitial()
        await viewModel.loadOlder()
        #expect(viewModel.messages.count == 40)

        await viewModel.loadOlder()
        #expect(viewModel.messages.count == 50)
        #expect(viewModel.messages.first?.text == "Message 1")
        #expect(!viewModel.hasMoreHistory)

        await viewModel.loadOlder()
        #expect(viewModel.messages.count == 50)
    }

    @Test func sendClearsDraftAndMarksMessageSent() async {
        let service = FakeChatService()
        let viewModel = makeViewModel(service)
        viewModel.draft = "  Hello  "

        await viewModel.send()

        #expect(viewModel.draft.isEmpty)
        #expect(viewModel.messages.map(\.text) == ["Hello"])
        #expect(viewModel.messages.first?.status == .sent)
        #expect(await service.sent.map(\.text) == ["Hello"])
    }

    @Test func blankDraftIsNotSent() async {
        let service = FakeChatService()
        let viewModel = makeViewModel(service)
        viewModel.draft = "   "

        await viewModel.send()

        #expect(viewModel.messages.isEmpty)
        #expect(await service.sent.isEmpty)
    }

    @Test func failedMessageStaysInListAndCanBeRetried() async throws {
        let service = FakeChatService()
        let viewModel = makeViewModel(service)
        await service.setFailSends(true)
        viewModel.draft = "Hi"

        await viewModel.send()
        let failed = try #require(viewModel.messages.first)
        #expect(failed.status == .failed)

        await service.setFailSends(false)
        await viewModel.retry(failed.id)

        #expect(viewModel.messages.count == 1)
        #expect(viewModel.messages.first?.status == .sent)
        #expect(await service.sent.count == 1)
    }

    @Test func serverEchoDoesNotDuplicateMessage() async throws {
        let viewModel = makeViewModel(FakeChatService())
        viewModel.draft = "Hello"
        await viewModel.send()
        let sent = try #require(viewModel.messages.first)

        viewModel.handle(.message(sent))

        #expect(viewModel.messages.count == 1)
    }

    @Test func incomingMessagesAreKeptInTimeOrder() async {
        let viewModel = makeViewModel(FakeChatService(history: makeHistory(count: 3)))
        await viewModel.loadInitial()
        let late = Message(conversationID: "c1", senderID: "alex", text: "Late", sentAt: referenceDate)

        viewModel.handle(.message(late))

        #expect(viewModel.messages.first?.text == "Late")
    }

    @Test func showsTypingFromOtherPeopleOnly() {
        let viewModel = makeViewModel(FakeChatService())

        viewModel.handle(.typing(conversationID: "c1", userID: "me", isTyping: true))
        #expect(viewModel.typingUserIDs.isEmpty)

        viewModel.handle(.typing(conversationID: "c1", userID: "alex", isTyping: true))
        #expect(viewModel.typingUserIDs == ["alex"])

        let reply = Message(conversationID: "c1", senderID: "alex", text: "Hey", sentAt: .now)
        viewModel.handle(.message(reply))
        #expect(viewModel.typingUserIDs.isEmpty)
    }

    @Test func ignoresEventsFromOtherConversations() {
        let viewModel = makeViewModel(FakeChatService())
        let other = Message(conversationID: "c2", senderID: "alex", text: "Hey", sentAt: .now)

        viewModel.handle(.message(other))
        viewModel.handle(.typing(conversationID: "c2", userID: "alex", isTyping: true))

        #expect(viewModel.messages.isEmpty)
        #expect(viewModel.typingUserIDs.isEmpty)
    }

    @Test func typingIsSentOnceAndStoppedOnSend() async {
        let service = FakeChatService()
        let viewModel = makeViewModel(service)

        viewModel.draft = "H"
        await viewModel.draftChanged()
        viewModel.draft = "He"
        await viewModel.draftChanged()
        await viewModel.send()

        #expect(await service.typingUpdates == [true, false])
    }
}
