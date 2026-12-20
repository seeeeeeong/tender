import TenderApplication

public enum ConnectionTone: Equatable {
    case idle
    case searching
    case streaming
    case failed

    public init(state: ConnectionState) {
        switch state {
        case .idle: self = .idle
        case .connecting: self = .searching
        case .streaming: self = .streaming
        case .failed: self = .failed
        }
    }
}
