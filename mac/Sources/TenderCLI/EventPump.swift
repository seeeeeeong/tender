import AppKit

@MainActor
enum EventPump {
    static func run(for seconds: TimeInterval) {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            let slice = Date().addingTimeInterval(0.05)
            if let event = NSApp.nextEvent(matching: .any, until: slice, inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
        }
    }
}
