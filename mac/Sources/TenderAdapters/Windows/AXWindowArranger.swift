import AppKit
import ApplicationServices
import TenderDomain

@MainActor
public final class AXWindowArranger: WindowArrangerPort {
    private static let fullScreenAttribute = "AXFullScreen"
    private static let messagingTimeout: Float = 0.5
    private static let fullScreenExitAttempts = 30
    private static let fullScreenPollInterval: TimeInterval = 0.1
    private static let fullScreenSettleDelay: TimeInterval = 0.4

    private var known: [(id: WindowID, element: AXUIElement)] = []

    public init() {}

    public func focusedWindow() -> WindowSnapshot? {
        guard let application = NSWorkspace.shared.frontmostApplication,
              let window = Self.element(kAXFocusedWindowAttribute, of: Self.element(of: application)) else {
            return nil
        }
        return snapshot(of: window)
    }

    public func windows() -> [WindowSnapshot] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .flatMap { Self.elements(kAXWindowsAttribute, of: Self.element(of: $0)) }
            .filter(Self.isMovable)
            .compactMap(snapshot)
    }

    public func leaveFullScreen(_ window: WindowID) async -> WindowSnapshot? {
        guard let element = element(for: window) else {
            return nil
        }
        AXUIElementSetAttributeValue(element, Self.fullScreenAttribute as CFString, kCFBooleanFalse)
        for _ in 0..<Self.fullScreenExitAttempts {
            await Self.pause(Self.fullScreenPollInterval)
            if Self.bool(Self.fullScreenAttribute, of: element) != true {
                await Self.pause(Self.fullScreenSettleDelay)
                return snapshot(of: element)
            }
        }
        return nil
    }

    public func move(_ window: WindowID, to frame: ScreenRect) {
        guard let element = element(for: window) else {
            return
        }
        Self.set(kAXPositionAttribute, of: element, to: frame.cgRect.origin)
        Self.set(kAXSizeAttribute, of: element, to: frame.cgRect.size)
        Self.set(kAXPositionAttribute, of: element, to: frame.cgRect.origin)
    }

    private func snapshot(of element: AXUIElement) -> WindowSnapshot? {
        guard let position = Self.point(kAXPositionAttribute, of: element),
              let size = Self.size(kAXSizeAttribute, of: element) else {
            return nil
        }
        return WindowSnapshot(
            id: id(for: element),
            frame: ScreenRect(CGRect(origin: position, size: size)),
            isFullScreen: Self.bool(Self.fullScreenAttribute, of: element) == true
        )
    }

    private func id(for element: AXUIElement) -> WindowID {
        if let match = known.first(where: { CFEqual($0.element, element) }) {
            return match.id
        }
        let id = WindowID((known.last?.id.rawValue ?? 0) + 1)
        known.append((id, element))
        return id
    }

    private func element(for window: WindowID) -> AXUIElement? {
        known.first { $0.id == window }?.element
    }

    private static func element(of application: NSRunningApplication) -> AXUIElement {
        let element = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(element, messagingTimeout)
        return element
    }

    private static func isMovable(_ window: AXUIElement) -> Bool {
        string(kAXSubroleAttribute, of: window) == kAXStandardWindowSubrole
            && bool(kAXMinimizedAttribute, of: window) != true
    }

    private static func copy(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private static func element(_ attribute: String, of element: AXUIElement) -> AXUIElement? {
        guard let value = copy(attribute, of: element), CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private static func elements(_ attribute: String, of element: AXUIElement) -> [AXUIElement] {
        copy(attribute, of: element) as? [AXUIElement] ?? []
    }

    private static func string(_ attribute: String, of element: AXUIElement) -> String? {
        copy(attribute, of: element) as? String
    }

    private static func bool(_ attribute: String, of element: AXUIElement) -> Bool? {
        copy(attribute, of: element) as? Bool
    }

    private static func point(_ attribute: String, of element: AXUIElement) -> CGPoint? {
        var point = CGPoint.zero
        guard let value = axValue(attribute, of: element), AXValueGetValue(value, .cgPoint, &point) else {
            return nil
        }
        return point
    }

    private static func size(_ attribute: String, of element: AXUIElement) -> CGSize? {
        var size = CGSize.zero
        guard let value = axValue(attribute, of: element), AXValueGetValue(value, .cgSize, &size) else {
            return nil
        }
        return size
    }

    private static func axValue(_ attribute: String, of element: AXUIElement) -> AXValue? {
        guard let value = copy(attribute, of: element), CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        return unsafeBitCast(value, to: AXValue.self)
    }

    private static func set(_ attribute: String, of element: AXUIElement, to point: CGPoint) {
        var point = point
        guard let value = AXValueCreate(.cgPoint, &point) else {
            return
        }
        AXUIElementSetAttributeValue(element, attribute as CFString, value)
    }

    private static func set(_ attribute: String, of element: AXUIElement, to size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else {
            return
        }
        AXUIElementSetAttributeValue(element, attribute as CFString, value)
    }

    private static func pause(_ seconds: TimeInterval) async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                continuation.resume()
            }
        }
    }
}
