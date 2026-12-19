import AppKit
import TenderDomain

@MainActor
public final class ScreenDisplayLayout: DisplayLayoutPort {
    private static let screenNumberKey = NSDeviceDescriptionKey("NSScreenNumber")

    public init() {}

    public func displays() -> [DisplayArea] {
        let screens = NSScreen.screens
        guard let primaryHeight = screens.first?.frame.height else {
            return []
        }
        return screens.compactMap { screen in
            guard let number = screen.deviceDescription[Self.screenNumberKey] as? NSNumber else {
                return nil
            }
            let id = CGDirectDisplayID(number.uint32Value)
            return DisplayArea(
                id: DisplayID(id),
                frame: ScreenRect(cocoa: screen.frame, primaryDisplayHeight: primaryHeight),
                visibleFrame: ScreenRect(cocoa: screen.visibleFrame, primaryDisplayHeight: primaryHeight),
                isMain: CGDisplayIsMain(id) != 0
            )
        }
    }
}
