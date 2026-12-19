public struct PermissionRow: Equatable, Identifiable {
    public enum Kind: String {
        case screenRecording
        case accessibility
    }

    public let kind: Kind
    public let isGranted: Bool

    public init(kind: Kind, isGranted: Bool) {
        self.kind = kind
        self.isGranted = isGranted
    }

    public var id: Kind { kind }

    public var title: String {
        switch kind {
        case .screenRecording:
            return "Screen Recording"
        case .accessibility:
            return "Accessibility"
        }
    }

    public var detail: String {
        guard !isGranted else {
            return "Allowed"
        }
        switch kind {
        case .screenRecording:
            return "Needed to stream the Tender display"
        case .accessibility:
            return "Needed for touch, typing and window moves"
        }
    }

    public var actionTitle: String? {
        isGranted ? nil : "Open Settings"
    }
}
