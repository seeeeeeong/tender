import TenderDomain

@MainActor
public protocol ViewerSessionFactory: AnyObject {
    func makeSession(on link: ViewerLinkPort, preferences: StreamPreferences, observer: SessionObserverPort) -> ViewerSession
}

@MainActor
public protocol ViewerLinkFactory: AnyObject {
    func makeLink(to route: PhoneRoute, credentials: LinkCredentials) throws -> ViewerLinkPort
}
