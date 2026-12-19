import TenderDomain

enum SessionSignal: Sendable {
    case viewer(ViewerEvent)
    case preferences(StreamPreferences)
}

final class SessionSignals {
    let stream: AsyncThrowingStream<SessionSignal, Error>
    private let demand: AsyncStream<Void>.Continuation

    init(events: AsyncThrowingStream<ViewerEvent, Error>, preferences: AsyncStream<StreamPreferences>) {
        let (demands, demand) = AsyncStream.makeStream(of: Void.self)
        self.demand = demand
        stream = AsyncThrowingStream { continuation in
            let viewer = Task {
                do {
                    var iterator = events.makeAsyncIterator()
                    for await _ in demands {
                        guard let event = try await iterator.next() else {
                            break
                        }
                        continuation.yield(.viewer(event))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            let changes = Task {
                for await change in preferences {
                    continuation.yield(.preferences(change))
                }
            }
            continuation.onTermination = { _ in
                viewer.cancel()
                changes.cancel()
            }
        }
        demand.yield()
    }

    func viewerEventHandled() {
        demand.yield()
    }
}
