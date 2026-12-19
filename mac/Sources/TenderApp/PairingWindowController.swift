import AppKit
import SwiftUI

@MainActor
final class PairingWindowController: NSObject, NSWindowDelegate {
    private let model: MenuModel
    private var window: NSWindow?

    init(model: MenuModel) {
        self.model = model
    }

    func show() {
        if window == nil {
            model.beginPairing()
            let window = NSWindow(
                contentRect: .zero,
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.title = "Pair a Phone"
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(rootView: PairingView(model: model) { [weak self] in
                self?.window?.close()
            })
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        model.endPairing()
    }
}
