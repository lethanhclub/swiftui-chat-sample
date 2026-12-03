# SwiftUI Chat Sample

A small realtime chat app in SwiftUI with optimistic sending, retry, typing indicators, paging and auto-reconnect. It runs in demo mode with no server, or against a tiny local Node WebSocket server.

<!-- Record a short screen capture and save it as docs/demo.gif -->
<p align="center">
  <img src="docs/demo.gif" alt="Chat demo" width="300">
</p>

## Features

- Conversation list with last message, time and unread badge
- Chat screen that opens at the newest message and loads older pages as you scroll up
- Optimistic send: the message shows right away with Sending, Sent or Not sent, and failed messages can be retried
- Typing indicator, sent once when you start typing and cleared after a pause or on send
- WebSocket connection with exponential backoff reconnect and a "Reconnecting…" banner
- Demo mode with a mock service: replies after a typing pause, and any message containing "fail" fails once so Retry can be tested
- Unit tests with Swift Testing and a CI workflow

## Architecture

All logic lives in a local Swift package, `ChatCore`, so it is tested with `swift test` without a simulator. The app target only holds SwiftUI views.

```
App/                               # SwiftUI views only
├── ChatSampleApp.swift            # picks the mock or WebSocket service
├── ConversationListView.swift
├── ChatScreen.swift
└── ChatComponents.swift           # bubble, typing dots, input bar
ChatCore/
├── Sources/ChatCore/
│   ├── Models.swift               # Message, Conversation, ChatEvent
│   ├── ChatService.swift          # protocol the view models depend on
│   ├── MockChatService.swift      # demo mode
│   ├── WebSocketChatService.swift # REST history + WebSocket events
│   ├── Backoff.swift
│   ├── ChatViewModel.swift
│   └── ConversationListViewModel.swift
└── Tests/ChatCoreTests/
server/                            # Node + ws demo server, in-memory
project.yml                        # XcodeGen spec for ChatSample.xcodeproj
```

View models are `@MainActor @Observable` classes. Services are actors and push events through `AsyncStream`.

## Requirements

- Xcode 27.1 (Swift 6.4) on macOS Tahoe 26.6+. Xcode 26 also works.
- iOS 17+, Swift 6 language mode with complete concurrency checking
- Node 24 LTS or newer, only for the optional server
- [XcodeGen](https://github.com/yonaskolb/XcodeGen), only if you change `project.yml`

## How to run

Demo mode:

1. Open `ChatSample.xcodeproj`.
2. Run the `ChatSample` scheme on any iPhone simulator.

With the local server:

```bash
cd server
npm install
npm start          # listens on http://localhost:8080
```

In Xcode, open Product › Scheme › Edit Scheme › Run › Arguments and tick `CHAT_SERVER_URL`. Run the app on one simulator, then pick a different simulator model and run again. Each simulator uses its device name as the user, so the two can chat. To use another port, copy `server/.env.example` to `server/.env` and change the scheme value to match.

After editing `project.yml`, run `xcodegen generate`.

## Testing

```bash
swift test --package-path ChatCore
```

The tests cover paging, optimistic send, failure and retry, de-duplicating the server echo, message ordering, typing rules, unread counts, the backoff delays and the JSON wire format.

## Why I built it this way

- **Logic in a Swift package, views in the app.** Tests run in seconds on the command line and in CI, and the views stay thin.
- **A `ChatService` protocol with a mock and a WebSocket version.** View models never know which backend they talk to, so demo mode, previews and tests all use the same code paths.
- **Optimistic sending with client-side IDs.** The message appears instantly. The server echoes the same ID back, so the app marks it sent instead of adding a duplicate, and a retry cannot create a second copy.
- **Actors and `AsyncStream` instead of delegates or Combine.** Connection state stays inside the actor, and Swift 6 strict concurrency checks the threading at compile time.
- **XcodeGen.** The project file is generated from a short YAML file, which avoids `.pbxproj` merge conflicts on a team. The generated project is committed, so a clone opens directly in Xcode.
