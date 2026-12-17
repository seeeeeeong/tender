import Foundation
import TenderDomain

public final class ViewerSession {
    private let display: VirtualDisplayPort
    private let source: FrameSourcePort
    private let link: ViewerLinkPort
    private var displayID: DisplayID?
    private var geometry: DisplayGeometry?

    public init(display: VirtualDisplayPort, source: FrameSourcePort, link: ViewerLinkPort) {
        self.display = display
        self.source = source
        self.link = link
    }

    public func run(displayName: String) async throws {
        let screens = try await link.connect()
        do {
            for try await screen in screens {
                try await show(GeometryPolicy.geometry(for: screen), displayName: displayName)
            }
        } catch {
            await tearDown()
            throw error
        }
        await tearDown()
    }

    private func show(_ next: DisplayGeometry, displayName: String) async throws {
        guard next != geometry else {
            return
        }
        let id: DisplayID
        if let displayID {
            await source.stop()
            try await display.reconfigure(to: next)
            id = displayID
        } else {
            id = try await display.create(named: displayName, geometry: next)
            displayID = id
        }
        geometry = next
        try link.announceStream(next)
        let link = self.link
        try await source.start(display: id, geometry: next) { frame in
            try? link.accept(frame)
        }
    }

    private func tearDown() async {
        await source.stop()
        display.destroy()
        try? link.close()
        displayID = nil
        geometry = nil
    }
}
