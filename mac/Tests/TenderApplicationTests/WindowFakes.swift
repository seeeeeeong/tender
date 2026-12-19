import Foundation
import TenderDomain

final class FakeWindowArranger: WindowArrangerPort {
    var windowsByID: [WindowID: WindowSnapshot] = [:]
    var focused: WindowID?
    var frameAfterLeavingFullScreen: [WindowID: ScreenRect] = [:]
    var moves: [(WindowID, ScreenRect)] = []
    var leftFullScreen: [WindowID] = []

    init(windows: [WindowSnapshot] = [], focused: WindowID? = nil) {
        windowsByID = Dictionary(uniqueKeysWithValues: windows.map { ($0.id, $0) })
        self.focused = focused
    }

    func focusedWindow() -> WindowSnapshot? {
        focused.flatMap { windowsByID[$0] }
    }

    func windows() -> [WindowSnapshot] {
        windowsByID.values.sorted { $0.id.rawValue < $1.id.rawValue }
    }

    func leaveFullScreen(_ window: WindowID) async -> WindowSnapshot? {
        leftFullScreen.append(window)
        guard let frame = frameAfterLeavingFullScreen[window] else {
            return nil
        }
        let windowed = WindowSnapshot(id: window, frame: frame, isFullScreen: false)
        windowsByID[window] = windowed
        return windowed
    }

    func move(_ window: WindowID, to frame: ScreenRect) {
        moves.append((window, frame))
        windowsByID[window] = WindowSnapshot(id: window, frame: frame, isFullScreen: false)
    }

    func frame(of window: WindowID) -> ScreenRect? {
        windowsByID[window]?.frame
    }
}

final class FakeDisplayLayout: DisplayLayoutPort {
    var areas: [DisplayArea]

    init(areas: [DisplayArea]) {
        self.areas = areas
    }

    func displays() -> [DisplayArea] {
        areas
    }
}

final class RecordingHotkeys: HotkeyPort {
    var actions: [(KeyChord, @MainActor () async -> Void)] = []

    func register(_ chord: KeyChord, action: @escaping @MainActor () async -> Void) throws {
        actions.append((chord, action))
    }

    func press(_ chord: KeyChord) async {
        for (registered, action) in actions where registered == chord {
            await action()
        }
    }
}

final class RecordingInjector: InputInjectorPort {
    var injected: [InjectedInput] = []

    func inject(_ input: InjectedInput) {
        injected.append(input)
    }
}

enum TestDisplays {
    static let mainID = DisplayID(1)
    static let viewerID = DisplayID(7)
    static let main = DisplayArea(
        id: mainID,
        frame: ScreenRect(x: 0, y: 0, width: 1512, height: 982),
        visibleFrame: ScreenRect(x: 0, y: 33, width: 1512, height: 949),
        isMain: true
    )
    static let viewer = DisplayArea(
        id: viewerID,
        frame: ScreenRect(x: 1512, y: 0, width: 1224, height: 924),
        visibleFrame: ScreenRect(x: 1512, y: 24, width: 1224, height: 900),
        isMain: false
    )
}

final class FakeCursor: CursorPort {
    var current: ScreenPoint?
    var frames: [ScreenRect]
    private(set) var reads = 0

    init(at current: ScreenPoint? = ScreenPoint(x: 700, y: 500), frames: [ScreenRect] = [TestDisplays.main.frame, TestDisplays.viewer.frame]) {
        self.current = current
        self.frames = frames
    }

    func location() -> ScreenPoint? {
        reads += 1
        return current
    }

    func displayFrames() -> [ScreenRect] {
        frames
    }
}
