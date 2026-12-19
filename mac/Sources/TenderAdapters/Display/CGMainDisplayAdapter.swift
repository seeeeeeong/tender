import CoreGraphics
import TenderDomain

public final class CGMainDisplayAdapter: MainDisplayPort {
    public init() {}

    public func mainDisplay() -> MainDisplay? {
        let id = CGMainDisplayID()
        guard let mode = CGDisplayCopyDisplayMode(id) else {
            return nil
        }
        return MainDisplay(
            id: DisplayID(id),
            frame: ScreenRect(CGDisplayBounds(id)),
            pixelSize: PixelSize(width: mode.pixelWidth, height: mode.pixelHeight)
        )
    }
}
