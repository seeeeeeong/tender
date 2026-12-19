import Foundation

public protocol VirtualDisplayPort: AnyObject {
    func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID
    func reconfigure(to geometry: DisplayGeometry) async throws
    func globalFrame() -> ScreenRect?
    func destroy()
}

public protocol MainDisplayPort: AnyObject {
    func mainDisplay() -> MainDisplay?
}

public protocol FrameSourcePort: AnyObject {
    func start(
        display: DisplayID,
        size: PixelSize,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws
    func requestKeyframe()
    func stop() async
}

public protocol FrameSinkPort: AnyObject, Sendable {
    func accept(_ frame: EncodedFrame) throws
    func close() throws
}

public enum ViewerEvent: Equatable, Sendable {
    case screen(ViewerScreen)
    case frameRendered(presentationTime: TimeInterval)
    case keyframeRequested
    case framesDropped(Int)
    case input(ViewerInput)
    case trackpad(TrackpadInput)
    case navigate(NavigationDirection)
    case phoneName(String)
    case addresses([ViewerEndpoint])
}

public struct AuthenticatedPhone: Equatable, Sendable {
    public let phone: DeviceID
    public let key: PairingKey

    public init(phone: DeviceID, key: PairingKey) {
        self.phone = phone
        self.key = key
    }
}

public protocol ViewerLinkPort: FrameSinkPort {
    func authenticate() async throws -> AuthenticatedPhone
    func open() throws -> AsyncThrowingStream<ViewerEvent, Error>
    func announceStream(_ stream: PixelSize) throws
}

public protocol ClockPort: AnyObject, Sendable {
    func now() -> TimeInterval
}

@MainActor
public protocol SessionObserverPort: AnyObject {
    func streamStarted(_ stream: PixelSize)
    func latencyMeasured(_ summary: LatencySummary)
    func phoneNamed(_ name: String)
    func addressesReported(_ addresses: [ViewerEndpoint])
}

public protocol SchedulerPort: AnyObject, Sendable {
    func now() -> Date
    func sleep(for interval: TimeInterval) async throws
}

public protocol EndpointStorePort: AnyObject {
    func load() -> [ViewerEndpoint]
    func save(_ endpoints: [ViewerEndpoint])
}

public protocol StreamPreferencesStorePort: AnyObject {
    func load() -> StreamPreferences
    func save(_ preferences: StreamPreferences)
}

public protocol PairingStorePort: AnyObject {
    func load() throws -> [PairedPhone]
    func save(_ phones: [PairedPhone]) throws
}

public protocol MacIdentityStorePort: AnyObject {
    func load() throws -> DeviceID?
    func save(_ id: DeviceID) throws
}

public protocol RandomPort: AnyObject, Sendable {
    func bytes(count: Int) -> Data
}

public protocol NearbyPhonesPort: AnyObject, Sendable {
    func nearbyPhones() -> [NearbyPhone]
}

public protocol GatewayPort: AnyObject, Sendable {
    func defaultGateway() -> String?
}

public protocol InputInjectorPort: AnyObject {
    func inject(_ input: InjectedInput)
}

public protocol CursorPort: AnyObject {
    func location() -> ScreenPoint?
    func displayFrames() -> [ScreenRect]
}

@MainActor
public protocol PhoneScreenPort: AnyObject {
    var isRunning: Bool { get }
    func availability() -> PhoneScreenAvailability
    func attachedPhones() async -> [AttachedPhone]
    func start(_ window: PhoneScreenWindow, onExit: @escaping @MainActor (PhoneScreenExit) -> Void) throws
    func stop()
}

@MainActor
public protocol WindowArrangerPort: AnyObject {
    func focusedWindow() -> WindowSnapshot?
    func windows() -> [WindowSnapshot]
    func leaveFullScreen(_ window: WindowID) async -> WindowSnapshot?
    func move(_ window: WindowID, to frame: ScreenRect)
}

@MainActor
public protocol DisplayLayoutPort: AnyObject {
    func displays() -> [DisplayArea]
}

@MainActor
public protocol HotkeyPort: AnyObject {
    func register(_ chord: KeyChord, action: @escaping @MainActor () async -> Void) throws
}
