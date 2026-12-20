import AppKit
import TenderPresentation

@MainActor
enum MenuBarIcon {
    private static let size = NSSize(width: 18, height: 16)
    private static let lineWidth: CGFloat = 1.3
    private static let dashes: [CGFloat] = [1.6, 1.2]
    private static let leftPanel = [
        CGPoint(x: 1.5, y: 2),
        CGPoint(x: 7.9, y: 3.1),
        CGPoint(x: 7.9, y: 14.2),
        CGPoint(x: 1.5, y: 13.1),
    ]
    private static var cache: [ConnectionTone: NSImage] = [:]

    static func image(for tone: ConnectionTone) -> NSImage {
        if let image = cache[tone] {
            return image
        }
        let image = draw(tone)
        cache[tone] = image
        return image
    }

    private static func draw(_ tone: ConnectionTone) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            let left = panel(leftPanel)
            let right = panel(leftPanel.map { CGPoint(x: size.width - $0.x, y: $0.y) })
            NSColor.black.set()
            switch tone {
            case .streaming:
                left.fill()
                right.fill()
            case .searching:
                left.fill()
                right.stroke()
            case .idle:
                left.stroke()
                right.stroke()
            case .failed:
                [left, right].forEach {
                    $0.setLineDash(dashes, count: dashes.count, phase: 0)
                    $0.stroke()
                }
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Tender"
        return image
    }

    private static func panel(_ corners: [CGPoint]) -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: corners[0])
        corners.dropFirst().forEach(path.line(to:))
        path.close()
        path.lineWidth = lineWidth
        path.lineJoinStyle = .round
        return path
    }
}
