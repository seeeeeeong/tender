import Foundation
import TenderDomain

public enum PhoneScreenState: Equatable, Sendable {
    case checking
    case scrcpyMissing
    case adbMissing
    case blockedByMirroring
    case ready([AttachedPhone])
    case showing(AttachedPhone)
}

@MainActor
public final class PhoneScreenController {
    public static let windowTitle = "Phone"
    public static let windowInset: Double = 64
    public static let earlyExitWindow: TimeInterval = 5

    public private(set) var state: PhoneScreenState = .checking {
        didSet {
            if state != oldValue {
                onChange?()
            }
        }
    }

    public private(set) var problem: String? {
        didSet {
            if problem != oldValue {
                onChange?()
            }
        }
    }

    public var onChange: (() -> Void)?

    private let screen: PhoneScreenPort
    private let layout: DisplayLayoutPort
    private let tenderDisplay: () -> DisplayID?
    private var phones: [AttachedPhone] = []
    private var isMirroring = false

    public init(screen: PhoneScreenPort, layout: DisplayLayoutPort, tenderDisplay: @escaping () -> DisplayID?) {
        self.screen = screen
        self.layout = layout
        self.tenderDisplay = tenderDisplay
    }

    public func refresh() async {
        switch screen.availability() {
        case .scrcpyMissing:
            stopIfRunning()
            state = .scrcpyMissing
        case .adbMissing:
            stopIfRunning()
            state = .adbMissing
        case .available:
            let attached = await screen.attachedPhones()
            phones = attached
            settle()
        }
    }

    public func setMirroring(_ mirroring: Bool) {
        guard mirroring != isMirroring else {
            return
        }
        isMirroring = mirroring
        if mirroring {
            stopIfRunning()
            problem = nil
        }
        switch state {
        case .ready, .showing, .blockedByMirroring:
            settle(replacingShowing: mirroring)
        case .checking, .scrcpyMissing, .adbMissing:
            break
        }
    }

    public func show(_ phone: AttachedPhone) {
        guard case .ready = state else {
            return
        }
        problem = nil
        let window = PhoneScreenWindow(serial: phone.serial, title: Self.windowTitle, frame: placement())
        do {
            try screen.start(window) { [weak self] exit in
                self?.screenClosed(exit)
            }
            state = .showing(phone)
        } catch {
            problem = "scrcpy could not start: \(error.localizedDescription)"
        }
    }

    public func hide() {
        guard case .showing = state else {
            return
        }
        screen.stop()
        settle(replacingShowing: true)
    }

    private func settle(replacingShowing: Bool = false) {
        if case .showing = state, !replacingShowing {
            return
        }
        state = isMirroring ? .blockedByMirroring : .ready(phones)
    }

    private func stopIfRunning() {
        if screen.isRunning {
            screen.stop()
        }
    }

    private func screenClosed(_ exit: PhoneScreenExit) {
        guard case .showing = state, !screen.isRunning else {
            return
        }
        if exit.runTime < Self.earlyExitWindow, let line = exit.lastErrorLine {
            problem = line
        }
        settle(replacingShowing: true)
    }

    private func placement() -> ScreenRect? {
        let displays = layout.displays()
        let excluded = tenderDisplay()
        let candidates = ([displays.main].compactMap { $0 } + displays).filter { $0.id != excluded }
        guard let frame = candidates.first?.frame else {
            return nil
        }
        return ScreenRect(
            x: frame.x + Self.windowInset,
            y: frame.y + Self.windowInset,
            width: max(frame.width - 2 * Self.windowInset, 0),
            height: max(frame.height - 2 * Self.windowInset, 0)
        )
    }
}
