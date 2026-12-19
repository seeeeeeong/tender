import CGVirtualDisplayBridge
import Foundation
import TenderDomain

public enum VirtualDisplayError: Error, Equatable {
    case unsupportedScale(Int)
    case creationRejected
    case modeRejected(DisplayGeometry)
    case hiDPIModeUnavailable(DisplayGeometry)
    case notCreated
}

extension VirtualDisplayError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .unsupportedScale(scale):
            return "A display scale of \(scale)x is not supported"
        case .creationRejected:
            return "macOS refused to create the Tender display"
        case let .modeRejected(geometry), let .hiDPIModeUnavailable(geometry):
            return "macOS has no \(geometry.widthPoints) x \(geometry.heightPoints) HiDPI mode for the Tender display"
        case .notCreated:
            return "The Tender display does not exist"
        }
    }
}

public final class CGVirtualDisplayAdapter: VirtualDisplayPort {
    private static let supportedScale = 2
    private static let maxPixels: UInt32 = 8192
    private static let refreshRate: CGFloat = 60
    private static let modeLookupAttempts = 30
    private static let modeLookupInterval: UInt64 = 100_000_000

    private var display: CGVirtualDisplay?

    public init() {}

    public func create(named name: String, geometry: DisplayGeometry) async throws -> DisplayID {
        try Self.requireSupportedScale(geometry)
        guard let display = CGVirtualDisplay(descriptor: Self.descriptor(named: name)) else {
            throw VirtualDisplayError.creationRejected
        }
        try Self.apply(geometry, to: display)
        try await Self.selectHiDPIMode(geometry, on: display.displayID)
        self.display = display
        return DisplayID(display.displayID)
    }

    public func reconfigure(to geometry: DisplayGeometry) async throws {
        try Self.requireSupportedScale(geometry)
        guard let display else {
            throw VirtualDisplayError.notCreated
        }
        try Self.apply(geometry, to: display)
        try await Self.selectHiDPIMode(geometry, on: display.displayID)
    }

    public func globalFrame() -> ScreenRect? {
        display.map { ScreenRect(CGDisplayBounds($0.displayID)) }
    }

    public func destroy() {
        display = nil
    }

    private static func requireSupportedScale(_ geometry: DisplayGeometry) throws {
        guard geometry.scale == supportedScale else {
            throw VirtualDisplayError.unsupportedScale(geometry.scale)
        }
    }

    private static func descriptor(named name: String) -> CGVirtualDisplayDescriptor {
        let descriptor = CGVirtualDisplayDescriptor()
        descriptor.queue = DispatchQueue.main
        descriptor.name = name
        descriptor.maxPixelsWide = maxPixels
        descriptor.maxPixelsHigh = maxPixels
        descriptor.sizeInMillimeters = CGSize(width: 160, height: 145)
        descriptor.vendorID = 0x7E4D
        descriptor.productID = 0x0001
        descriptor.serialNum = 0x0001
        return descriptor
    }

    private static func selectHiDPIMode(_ geometry: DisplayGeometry, on displayID: CGDirectDisplayID) async throws {
        let mode = try await hiDPIMode(for: geometry, on: displayID)
        var configuration: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&configuration) == .success else {
            throw VirtualDisplayError.modeRejected(geometry)
        }
        guard CGConfigureDisplayWithDisplayMode(configuration, displayID, mode, nil) == .success else {
            CGCancelDisplayConfiguration(configuration)
            throw VirtualDisplayError.modeRejected(geometry)
        }
        guard CGCompleteDisplayConfiguration(configuration, .forSession) == .success else {
            throw VirtualDisplayError.modeRejected(geometry)
        }
    }

    private static func hiDPIMode(for geometry: DisplayGeometry, on displayID: CGDirectDisplayID) async throws -> CGDisplayMode {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue] as CFDictionary
        for _ in 0..<modeLookupAttempts {
            let modes = CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode] ?? []
            if let mode = modes.first(where: { matches($0, geometry) }) {
                return mode
            }
            try await Task.sleep(nanoseconds: modeLookupInterval)
        }
        throw VirtualDisplayError.hiDPIModeUnavailable(geometry)
    }

    private static func matches(_ mode: CGDisplayMode, _ geometry: DisplayGeometry) -> Bool {
        mode.width == geometry.widthPoints
            && mode.height == geometry.heightPoints
            && mode.pixelWidth == geometry.widthPixels
            && mode.pixelHeight == geometry.heightPixels
    }

    private static func apply(_ geometry: DisplayGeometry, to display: CGVirtualDisplay) throws {
        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = 1
        settings.modes = [
            CGVirtualDisplayMode(
                width: UInt(geometry.widthPoints),
                height: UInt(geometry.heightPoints),
                refreshRate: refreshRate
            ),
        ]
        guard display.apply(settings) else {
            throw VirtualDisplayError.modeRejected(geometry)
        }
    }
}
