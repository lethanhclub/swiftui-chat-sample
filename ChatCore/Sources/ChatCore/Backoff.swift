import Foundation

/// Exponential reconnect delay: 1s, 2s, 4s, 8s … capped at `maximum`.
public struct Backoff: Sendable {
    public var base: Duration
    public var maximum: Duration

    public init(base: Duration = .seconds(1), maximum: Duration = .seconds(30)) {
        self.base = base
        self.maximum = maximum
    }

    public func delay(forAttempt attempt: Int) -> Duration {
        guard attempt > 0 else { return .zero }
        let exponent = min(attempt - 1, 16)
        return min(base * (1 << exponent), maximum)
    }
}
