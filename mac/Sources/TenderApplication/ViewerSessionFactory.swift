import TenderDomain

@MainActor
public protocol ViewerSessionFactory: AnyObject {
    func makeSession(for endpoint: ViewerEndpoint, observer: SessionObserverPort) throws -> ViewerSession
}
