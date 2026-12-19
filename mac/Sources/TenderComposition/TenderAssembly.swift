import Foundation
import TenderAdapters
import TenderApplication
import TenderDomain

@MainActor
public final class TenderAssembly: ViewerSessionFactory, ViewerLinkFactory {
    public static let displayName = "Tender"
    public static let keychainServiceVariable = "TENDER_KEYCHAIN_SERVICE"

    public let pairing: PairingService

    private let windows = WindowShuttle(arranger: AXWindowArranger(), layout: ScreenDisplayLayout())
    private let hotkeys = CarbonHotkeys()
    private let random = SecureRandom()
    private let nearby = BonjourPhoneBrowser()
    private let gateway = SystemGateway()
    private let scheduler = SystemScheduler()
    private let decorateLink: (ViewerLinkPort) -> ViewerLinkPort

    public init(decorateLink: @escaping (ViewerLinkPort) -> ViewerLinkPort = { $0 }) {
        self.decorateLink = decorateLink
        let service = ProcessInfo.processInfo.environment[Self.keychainServiceVariable] ?? KeychainPairingStore.defaultService
        pairing = PairingService(
            store: KeychainPairingStore(service: service),
            identity: KeychainMacIdentityStore(service: service),
            random: random,
            macName: Host.current().localizedName ?? "Mac"
        )
    }

    public func bindWindowShortcuts() throws {
        try windows.bindShortcuts(to: hotkeys)
    }

    public func makeLink(to route: PhoneRoute, credentials: LinkCredentials) throws -> ViewerLinkPort {
        decorateLink(try TCPViewerLink(route: route, credentials: credentials, random: random))
    }

    public func makeSession(on link: ViewerLinkPort, preferences: StreamPreferences, observer: SessionObserverPort) -> ViewerSession {
        ViewerSession(
            display: CGVirtualDisplayAdapter(),
            mainDisplay: CGMainDisplayAdapter(),
            source: ScreenCaptureFrameSource(),
            link: link,
            clock: HostClock(),
            observer: observer,
            injector: CGEventInputInjector(),
            cursor: CGCursor(),
            windows: windows,
            preferences: preferences
        )
    }

    public func makePhoneScreen() -> PhoneScreenController {
        PhoneScreenController(screen: ScrcpyPhoneScreen(), layout: ScreenDisplayLayout()) { [windows] in
            windows.viewerDisplay
        }
    }

    public func makeConnector() -> PhoneConnector {
        PhoneConnector(pairing: pairing, links: self, nearby: nearby, gateway: gateway, scheduler: scheduler)
    }

    public func makeConnectionCoordinator(
        store: EndpointStorePort = UserDefaultsEndpointStore(),
        preferenceStore: StreamPreferencesStorePort = UserDefaultsPreferencesStore()
    ) -> ConnectionCoordinator {
        ConnectionCoordinator(
            connector: makeConnector(),
            sessions: self,
            pairing: pairing,
            scheduler: scheduler,
            store: store,
            preferenceStore: preferenceStore,
            displayName: Self.displayName
        )
    }
}
