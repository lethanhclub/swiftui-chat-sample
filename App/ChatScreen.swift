import ChatCore
import SwiftUI

struct ChatScreen: View {
    let listViewModel: ConversationListViewModel
    @State private var viewModel: ChatViewModel

    init(conversation: Conversation, listViewModel: ConversationListViewModel) {
        self.listViewModel = listViewModel
        _viewModel = State(initialValue: ChatViewModel(conversation: conversation, service: listViewModel.service))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 6) {
                    if viewModel.hasMoreHistory, !viewModel.messages.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding()
                            .onAppear {
                                Task { await loadOlder(keepingPositionWith: proxy) }
                            }
                    }
                    ForEach(viewModel.messages) { message in
                        MessageBubble(message: message, isMine: message.senderID == viewModel.currentUserID) {
                            Task { await viewModel.retry(message.id) }
                        }
                        .id(message.id)
                    }
                    if !viewModel.typingUserIDs.isEmpty {
                        TypingIndicator()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: viewModel.messages.last?.id) { _, lastID in
                guard let lastID else { return }
                withAnimation { proxy.scrollTo(lastID, anchor: .bottom) }
            }
        }
        .overlay {
            if viewModel.isLoading, viewModel.messages.isEmpty {
                ProgressView()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MessageInputBar(text: $viewModel.draft, canSend: viewModel.canSend) {
                Task { await viewModel.send() }
            }
        }
        .navigationTitle(viewModel.conversation.title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: viewModel.draft) {
            Task { await viewModel.draftChanged() }
        }
        .task { await viewModel.loadInitial() }
        .task { await viewModel.start() }
        .onAppear { listViewModel.open(viewModel.conversation.id) }
        .onDisappear { listViewModel.close(viewModel.conversation.id) }
    }

    /// Loads older messages, then scrolls back to the message that was on top so the view does not jump.
    private func loadOlder(keepingPositionWith proxy: ScrollViewProxy) async {
        let anchor = viewModel.messages.first?.id
        await viewModel.loadOlder()
        if let anchor {
            proxy.scrollTo(anchor, anchor: .top)
        }
    }
}
