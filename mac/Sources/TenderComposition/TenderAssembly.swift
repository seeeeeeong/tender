import TenderAdapters
import TenderApplication
import TenderDomain

@MainActor
public final class TenderAssembly: ViewerSessionFactory {
    public static let displayName = "Tender"

    private let windows = WindowShuttle(arranger: AXWindowArranger(), layout: ScreenDisplayLayout())
    private let hotkeys = CarbonHotkeys()
    private let decorateLink: (ViewerLinkPort) -> ViewerLinkPort

    public init(decorateLink: @escaping (ViewerLinkPort) -> ViewerLinkPort = { $0 }) {
        self.decorateLink = decorateLink
    }

    public func bindWindowShortcuts() throws {
        try windows.bindShortcuts(to: hotkeys)
    }

    public func makeSession(for endpoint: ViewerEndpoint, observer: SessionObserverPort) throws -> ViewerSession {
        let link = try TCPViewerLink(host: endpoint.host, port: endpoint.port)
        return ViewerSession(
            display: CGVirtualDisplayAdapter(),
            source: ScreenCaptureFrameSource(),
            link: decorateLink(link),
            clock: HostClock(),
            observer: observer,
            injector: CGEventInputInjector(),
            windows: windows
        )
    }

    public func makeConnectionCoordinator(store: EndpointStorePort = UserDefaultsEndpointStore()) -> ConnectionCoordinator {
        ConnectionCoordinator(
            sessions: self,
            scheduler: SystemScheduler(),
            store: store,
            displayName: Self.displayName
        )
    }
}
