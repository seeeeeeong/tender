import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

public struct QRCode: Equatable {
    public static let quietZone = 4

    public let size: Int
    private let modules: [Bool]

    public init(size: Int, modules: [Bool]) {
        precondition(modules.count == size * size)
        self.size = size
        self.modules = modules
    }

    public init?(encoding text: String) {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let image = filter.outputImage,
              let rendered = CIContext().createCGImage(image, from: image.extent),
              let modules = Self.darkPixels(of: rendered) else {
            return nil
        }
        self.init(size: rendered.width, modules: modules)
    }

    public func isDark(x: Int, y: Int) -> Bool {
        guard (0..<size).contains(x), (0..<size).contains(y) else {
            return false
        }
        return modules[y * size + x]
    }

    public func image(pixelsPerModule scale: Int) -> CGImage? {
        let side = (size + Self.quietZone * 2) * scale
        var pixels = [UInt8](repeating: 255, count: side * side)
        for y in 0..<side {
            for x in 0..<side where isDark(x: x / scale - Self.quietZone, y: y / scale - Self.quietZone) {
                pixels[y * side + x] = 0
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else {
            return nil
        }
        return CGImage(
            width: side,
            height: side,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: side,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    public func terminalLines() -> [String] {
        let range = -Self.quietZone..<(size + Self.quietZone)
        return stride(from: range.lowerBound, to: range.upperBound, by: 2).map { y in
            String(range.map { x in
                switch (isDark(x: x, y: y), isDark(x: x, y: y + 1) || y + 1 >= range.upperBound) {
                case (false, false): "█"
                case (false, true): "▀"
                case (true, false): "▄"
                case (true, true): " "
                }
            })
        }
    }

    private static func darkPixels(of image: CGImage) -> [Bool]? {
        let width = image.width
        let height = image.height
        guard width == height else {
            return nil
        }
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else {
                return false
            }
            context.interpolationQuality = .none
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? pixels.map { $0 < 128 } : nil
    }
}
