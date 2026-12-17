public protocol VirtualDisplayPort: AnyObject {
    func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID
    func reconfigure(to geometry: DisplayGeometry) async throws
    func destroy()
}

public protocol FrameSourcePort: AnyObject {
    func start(
        display: DisplayID,
        geometry: DisplayGeometry,
        deliver: @escaping @Sendable (EncodedFrame) -> Void
    ) async throws
    func stop() async
}

public protocol FrameSinkPort: AnyObject, Sendable {
    func accept(_ frame: EncodedFrame) throws
    func close() throws
}

public protocol ViewerLinkPort: FrameSinkPort {
    func connect() async throws -> AsyncThrowingStream<ViewerScreen, Error>
    func announceStream(_ geometry: DisplayGeometry) throws
}
