import ChatCore
import SwiftUI

struct MessageBubble: View {
    let message: Message
    let isMine: Bool
    let onRetry: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            if isMine { Spacer(minLength: 48) }
            if isMine, message.status == .failed {
                Button(action: onRetry) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.red)
                }
                .accessibilityLabel("Retry sending")
            }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 2) {
                Text(message.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .foregroundStyle(isMine ? Color.white : Color.primary)
                    .background(
                        isMine ? Color.accentColor : Color(.secondarySystemBackground),
                        in: .rect(cornerRadius: 18)
                    )
                    .opacity(message.status == .sending ? 0.6 : 1)
                if isMine {
                    StatusLabel(status: message.status)
                }
            }
            if !isMine { Spacer(minLength: 48) }
        }
    }
}

struct StatusLabel: View {
    let status: Message.Status

    var body: some View {
        switch status {
        case .sending:
            Text("Sending…").font(.caption2).foregroundStyle(.secondary)
        case .sent:
            Text("Sent").font(.caption2).foregroundStyle(.secondary)
        case .failed:
            Text("Not sent. Tap ! to retry").font(.caption2).foregroundStyle(.red)
        }
    }
}

struct TypingIndicator: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.35)) { context in
            let active = Int(context.date.timeIntervalSinceReferenceDate / 0.35) % 3
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .frame(width: 7, height: 7)
                        .opacity(index == active ? 1 : 0.3)
                }
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 18))
        }
        .accessibilityLabel("Typing")
    }
}

struct MessageInputBar: View {
    @Binding var text: String
    let canSend: Bool
    let onSend: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Message", text: $text, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
            Button(action: onSend) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 32))
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
