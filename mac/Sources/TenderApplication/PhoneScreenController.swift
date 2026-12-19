import Foundation
import TenderDomain

public enum PhoneScreenState: Equatable, Sendable {
    case checking
    case scrcpyMissing
    case adbMissing
    case ready([AttachedPhone])
    case showing(AttachedPhone)
}

@MainActor
public final class PhoneScreenController {
    public static let windowTitle = "Phone"
    public static let windowInset: Double = 64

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
    private let mainDisplay: MainDisplayPort
    private var phones: [AttachedPhone] = []

    public init(screen: PhoneScreenPort, mainDisplay: MainDisplayPort) {
        self.screen = screen
        self.mainDisplay = mainDisplay
    }

    public func refresh() async {
        switch screen.availability() {
        case .scrcpyMissing:
            stopIfShowing()
            state = .scrcpyMissing
        case .adbMissing:
            stopIfShowing()
            state = .adbMissing
        case .available:
            let attached = await screen.attachedPhones()
            phones = attached
            if case .showing = state {
                return
            }
            state = .ready(attached)
        }
    }

    public func show(_ phone: AttachedPhone) {
        guard case .ready = state else {
            return
        }
        let window = PhoneScreenWindow(serial: phone.serial, title: Self.windowTitle, frame: placement())
        do {
            try screen.start(window) { [weak self] in
                self?.screenClosed()
            }
            problem = nil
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
        state = .ready(phones)
    }

    private func stopIfShowing() {
        if screen.isRunning {
            screen.stop()
        }
    }

    private func screenClosed() {
        guard case .showing = state, !screen.isRunning else {
            return
        }
        state = .ready(phones)
    }

    private func placement() -> ScreenRect? {
        guard let frame = mainDisplay.mainDisplay()?.frame else {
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
