public struct PermissionNotice: Equatable {
    public let missing: [PermissionRow]

    public init(rows: [PermissionRow]) {
        missing = rows.filter { !$0.isGranted }
    }

    public var isVisible: Bool { !missing.isEmpty }
}
