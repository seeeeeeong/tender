import AppKit
import TenderDomain

@MainActor
final class MotionTestWindow {
    private static let size = NSSize(width: 640, height: 400)
    private static let boxSize: CGFloat = 80

    private let window: NSWindow
    private let label = NSTextField(labelWithString: "")
    private let box = NSView()
    private let startedAt = Date()
    private let tickInterval: TimeInterval
    private var timer: Timer?

    init?(on display: DisplayID, tickInterval: TimeInterval) {
        self.tickInterval = tickInterval
        guard let screen = NSScreen.screens.first(where: { Self.id(of: $0) == display.rawValue }) else {
            return nil
        }
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = "Tender motion test"
        window.setFrameOrigin(NSPoint(
            x: screen.frame.midX - Self.size.width / 2,
            y: screen.frame.midY - Self.size.height / 2
        ))
        layOut()
    }

    static func showWhenDisplayAppears(named name: String, tickInterval: TimeInterval) async {
        for _ in 0..<40 {
            if let screen = NSScreen.screens.first(where: { $0.localizedName == name }),
               let id = id(of: screen),
               let window = MotionTestWindow(on: DisplayID(id), tickInterval: tickInterval) {
                window.show()
                retained.append(window)
                return
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
    }

    private static var retained: [MotionTestWindow] = []

    func show() {
        window.orderFrontRegardless()
        timer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func close() {
        timer?.invalidate()
        window.close()
    }

    private func layOut() {
        guard let content = window.contentView else {
            return
        }
        label.font = .monospacedDigitSystemFont(ofSize: 48, weight: .bold)
        label.frame = NSRect(x: 24, y: Self.size.height - 120, width: Self.size.width - 48, height: 64)
        box.wantsLayer = true
        box.layer?.backgroundColor = NSColor.systemOrange.cgColor
        box.frame = NSRect(x: 0, y: 40, width: Self.boxSize, height: Self.boxSize)
        content.addSubview(label)
        content.addSubview(box)
    }

    private func tick() {
        let elapsed = Date().timeIntervalSince(startedAt)
        label.stringValue = String(format: "%.2f s", elapsed)
        let travel = Self.size.width - Self.boxSize
        let phase = elapsed.truncatingRemainder(dividingBy: 2) / 2
        box.setFrameOrigin(NSPoint(x: travel * CGFloat(phase), y: 40))
    }

    private static func id(of screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
