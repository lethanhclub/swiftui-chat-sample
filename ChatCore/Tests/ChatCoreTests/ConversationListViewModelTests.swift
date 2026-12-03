import Foundation
import Testing
@testable import ChatCore

@MainActor
struct ConversationListViewModelTests {
    let older = Conversation(
        id: "a",
        title: "Alex",
        lastMessage: Message(conversationID: "a", senderID: "alex", text: "Old", sentAt: referenceDate)
    )
    let newer = Conversation(
        id: "b",
        title: "Team",
        lastMessage: Message(conversationID: "b", senderID: "team", text: "New", sentAt: referenceDate + 60)
    )

    func makeLoadedViewModel() async -> ConversationListViewModel {
        let viewModel = ConversationListViewModel(service: FakeChatService(conversations: [older, newer]))
        await viewModel.load()
        return viewModel
    }

    @Test func sortsNewestConversationFirst() async {
        let viewModel = await makeLoadedViewModel()

        #expect(viewModel.conversations.map(\.id) == ["b", "a"])
    }

    @Test func incomingMessageMovesConversationToTopAndCountsUnread() async {
        let viewModel = await makeLoadedViewModel()
        let message = Message(conversationID: "a", senderID: "alex", text: "Ping", sentAt: .now)

        viewModel.handle(.message(message))

        #expect(viewModel.conversations.map(\.id) == ["a", "b"])
        #expect(viewModel.conversations.first?.lastMessage?.text == "Ping")
        #expect(viewModel.conversations.first?.unreadCount == 1)
    }

    @Test func openConversationDoesNotCountUnread() async {
        let viewModel = await makeLoadedViewModel()
        viewModel.open("a")

        viewModel.handle(.message(Message(conversationID: "a", senderID: "alex", text: "Ping", sentAt: .now)))

        #expect(viewModel.conversations.first?.unreadCount == 0)
    }

    @Test func ownMessagesDoNotCountUnread() async {
        let viewModel = await makeLoadedViewModel()

        viewModel.handle(.message(Message(conversationID: "a", senderID: "me", text: "Hi", sentAt: .now)))

        #expect(viewModel.conversations.first?.unreadCount == 0)
    }

    @Test func tracksConnectionState() {
        let viewModel = ConversationListViewModel(service: FakeChatService())

        viewModel.handle(.connection(.reconnecting(attempt: 2)))

        #expect(viewModel.connection == .reconnecting(attempt: 2))
    }
}
