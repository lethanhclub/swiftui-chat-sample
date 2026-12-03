import ChatCore
import SwiftUI
import UIKit

@main
struct ChatSampleApp: App {
    @State private var listViewModel = ConversationListViewModel(service: Self.makeService())

    var body: some Scene {
        WindowGroup {
            ConversationListView(viewModel: listViewModel)
        }
    }

    /// Uses the local Node server when CHAT_SERVER_URL is set in the scheme, otherwise the in-memory demo.
    private static func makeService() -> any ChatService {
        let value = ProcessInfo.processInfo.environment["CHAT_SERVER_URL"] ?? ""
        guard !value.isEmpty, let url = URL(string: value) else {
            return MockChatService()
        }
        // Each simulator model has a different name, so two simulators chat as two users.
        return WebSocketChatService(baseURL: url, userID: UIDevice.current.name)
    }
}
