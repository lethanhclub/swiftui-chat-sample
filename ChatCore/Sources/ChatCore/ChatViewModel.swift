import Foundation
import Observation

@MainActor
@Observable
public final class ChatViewModel {
    public let conversation: Conversation
    public private(set) var messages: [Message] = []
    public var draft = ""
    public private(set) var isLoading = false
    public private(set) var isLoadingOlder = false
    public private(set) var hasMoreHistory = true
    public private(set) var typingUserIDs: Set<String> = []
    public private(set) var errorMessage: String?

    @ObservationIgnored private let service: any ChatService
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private let typingTimeout: Duration
    @ObservationIgnored private var isTypingSent = false
    @ObservationIgnored private var stopTypingTask: Task<Void, Never>?

    public init(
        conversation: Conversation,
        service: any ChatService,
        pageSize: Int = 30,
        typingTimeout: Duration = .seconds(3)
    ) {
        self.conversation = conversation
        self.service = service
        self.pageSize = pageSize
        self.typingTimeout = typingTimeout
    }

    public var currentUserID: String { service.currentUserID }

    public var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Listens for realtime events until the calling task is cancelled.
    public func start() async {
        for await event in await service.events() {
            handle(event)
        }
    }

    // MARK: - History

    public func loadInitial() async {
        guard messages.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await service.messages(in: conversation.id, before: nil, limit: pageSize)
            hasMoreHistory = page.count == pageSize
            errorMessage = nil
            merge(page)
        } catch {
            errorMessage = "Could not load messages."
        }
    }

    public func loadOlder() async {
        guard hasMoreHistory, !isLoading, !isLoadingOlder, let oldest = messages.first else { return }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            let page = try await service.messages(in: conversation.id, before: oldest.sentAt, limit: pageSize)
            hasMoreHistory = page.count == pageSize
            merge(page)
        } catch {
            errorMessage = "Could not load older messages."
        }
    }

    // MARK: - Sending

    /// Shows the message right away, then sends it. A failure leaves it in the list marked `.failed`.
    public func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
        let message = Message(
            conversationID: conversation.id,
            senderID: currentUserID,
            text: text,
            sentAt: .now,
            status: .sending
        )
        messages.append(message)
        await stopTyping()
        await deliver(message.id)
    }

    public func retry(_ id: Message.ID) async {
        guard messages.first(where: { $0.id == id })?.status == .failed else { return }
        await deliver(id)
    }

    private func deliver(_ id: Message.ID) async {
        guard var outgoing = messages.first(where: { $0.id == id }) else { return }
        outgoing.status = .sending
        setStatus(.sending, for: id)
        do {
            try await service.send(outgoing)
            setStatus(.sent, for: id)
        } catch {
            setStatus(.failed, for: id)
        }
    }

    // MARK: - Typing

    /// Call on every draft change. Sends "typing" once, then "stopped" after a pause or on send.
    public func draftChanged() async {
        stopTypingTask?.cancel()
        guard canSend else {
            await stopTyping()
            return
        }
        if !isTypingSent {
            isTypingSent = true
            await service.setTyping(true, in: conversation.id)
        }
        stopTypingTask = Task { [weak self, typingTimeout] in
            try? await Task.sleep(for: typingTimeout)
            guard !Task.isCancelled else { return }
            await self?.stopTyping()
        }
    }

    private func stopTyping() async {
        stopTypingTask?.cancel()
        stopTypingTask = nil
        guard isTypingSent else { return }
        isTypingSent = false
        await service.setTyping(false, in: conversation.id)
    }

    // MARK: - Realtime events

    public func handle(_ event: ChatEvent) {
        switch event {
        case .message(let message):
            guard message.conversationID == conversation.id else { return }
            typingUserIDs.remove(message.senderID)
            if let index = messages.firstIndex(where: { $0.id == message.id }) {
                messages[index].status = .sent
            } else {
                merge([message])
            }
        case let .typing(conversationID, userID, isTyping):
            guard conversationID == conversation.id, userID != currentUserID else { return }
            if isTyping {
                typingUserIDs.insert(userID)
            } else {
                typingUserIDs.remove(userID)
            }
        case .connection:
            break
        }
    }

    // MARK: - Helpers

    private func setStatus(_ status: Message.Status, for id: Message.ID) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].status = status
    }

    /// Adds messages that are not in the list yet and keeps everything in time order.
    private func merge(_ incoming: [Message]) {
        let known = Set(messages.map(\.id))
        let new = incoming.filter { !known.contains($0.id) }
        guard !new.isEmpty else { return }
        messages = (messages + new).sorted { lhs, rhs in
            (lhs.sentAt, lhs.id.uuidString) < (rhs.sentAt, rhs.id.uuidString)
        }
    }
}
