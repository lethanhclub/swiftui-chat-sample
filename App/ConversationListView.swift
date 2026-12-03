import ChatCore
import SwiftUI

struct ConversationListView: View {
    let viewModel: ConversationListViewModel

    var body: some View {
        NavigationStack {
            List(viewModel.conversations) { conversation in
                NavigationLink(value: conversation) {
                    ConversationRow(conversation: conversation)
                }
            }
            .listStyle(.plain)
            .overlay { overlay }
            .safeAreaInset(edge: .top, spacing: 0) {
                ConnectionBanner(state: viewModel.connection)
            }
            .navigationTitle("Chats")
            .navigationDestination(for: Conversation.self) { conversation in
                ChatScreen(conversation: conversation, listViewModel: viewModel)
            }
            .refreshable { await viewModel.load() }
            .task { await viewModel.load() }
            .task { await viewModel.start() }
        }
    }

    @ViewBuilder
    private var overlay: some View {
        if viewModel.isLoading {
            ProgressView()
        } else if let error = viewModel.errorMessage, viewModel.conversations.isEmpty {
            ContentUnavailableView {
                Label("No conversations", systemImage: "bubble.left.and.bubble.right")
            } description: {
                Text(error)
            } actions: {
                Button("Try again") {
                    Task { await viewModel.load() }
                }
            }
        }
    }
}

struct ConversationRow: View {
    let conversation: Conversation

    var body: some View {
        HStack(spacing: 12) {
            Avatar(name: conversation.title)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(conversation.title)
                        .font(.headline)
                    Spacer()
                    if let date = conversation.lastMessage?.sentAt {
                        Text(date, format: .dateTime.hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Text(conversation.lastMessage?.text ?? "No messages yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    if conversation.unreadCount > 0 {
                        Text("\(conversation.unreadCount)")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.accentColor, in: .capsule)
                            .accessibilityLabel("\(conversation.unreadCount) unread")
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct Avatar: View {
    let name: String

    var body: some View {
        Text(initials)
            .font(.subheadline.bold())
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Color.indigo, in: .circle)
            .accessibilityHidden(true)
    }

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}

struct ConnectionBanner: View {
    let state: ConnectionState

    var body: some View {
        if let text {
            Text(text)
                .font(.footnote.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.2))
        }
    }

    private var text: String? {
        switch state {
        case .connected: return nil
        case .connecting: return "Connecting…"
        case .reconnecting(let attempt): return "Reconnecting… (attempt \(attempt))"
        case .disconnected: return "Offline"
        }
    }
}
