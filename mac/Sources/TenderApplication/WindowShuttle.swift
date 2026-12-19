import Foundation
import TenderDomain

@MainActor
public final class WindowShuttle {
    public static let sendChord = KeyChord(key: .right, modifiers: [.control, .option, .command])
    public static let returnChord = KeyChord(key: .left, modifiers: [.control, .option, .command])

    private let arranger: WindowArrangerPort
    private let layout: DisplayLayoutPort
    public private(set) var viewerDisplay: DisplayID?
    private var origins: [WindowID: ScreenRect] = [:]

    public init(arranger: WindowArrangerPort, layout: DisplayLayoutPort) {
        self.arranger = arranger
        self.layout = layout
    }

    public func bindShortcuts(to hotkeys: HotkeyPort) throws {
        try hotkeys.register(Self.sendChord) { [weak self] in
            await self?.sendFocusedWindow()
        }
        try hotkeys.register(Self.returnChord) { [weak self] in
            await self?.returnFocusedWindow()
        }
    }

    public func attach(_ display: DisplayID) {
        viewerDisplay = display
    }

    public func sendFocusedWindow() async {
        guard let viewerDisplay,
              let focused = arranger.focusedWindow(),
              let target = layout.displays().area(of: viewerDisplay),
              !isOnViewer(focused) else {
            return
        }
        guard let window = await windowedVersion(of: focused) else {
            return
        }
        let displays = layout.displays()
        guard let source = displays.area(containing: window.frame) ?? displays.main, source.id != target.id else {
            return
        }
        origins[window.id] = window.frame
        arranger.move(window.id, to: WindowPlacement.frame(
            window.frame,
            movedFrom: source.visibleFrame,
            into: target.visibleFrame
        ))
    }

    public func returnFocusedWindow() async {
        guard let focused = arranger.focusedWindow(), isOnViewer(focused) else {
            return
        }
        await bringBack(focused)
    }

    public func releaseDisplay() async {
        for window in arranger.windows() where isOnViewer(window) {
            await bringBack(window)
        }
        viewerDisplay = nil
        origins = [:]
    }

    private func bringBack(_ window: WindowSnapshot) async {
        guard let window = await windowedVersion(of: window) else {
            return
        }
        let displays = layout.displays()
        let origin = origins.removeValue(forKey: window.id)
        if let origin, displays.area(containing: origin) != nil {
            arranger.move(window.id, to: origin)
            return
        }
        guard let main = displays.main else {
            return
        }
        let source = displays.area(containing: window.frame)?.visibleFrame ?? window.frame
        arranger.move(window.id, to: WindowPlacement.frame(window.frame, movedFrom: source, into: main.visibleFrame))
    }

    private func windowedVersion(of window: WindowSnapshot) async -> WindowSnapshot? {
        guard window.isFullScreen else {
            return window
        }
        return await arranger.leaveFullScreen(window.id)
    }

    private func isOnViewer(_ window: WindowSnapshot) -> Bool {
        guard let viewerDisplay else {
            return false
        }
        return layout.displays().area(containing: window.frame)?.id == viewerDisplay
    }
}
