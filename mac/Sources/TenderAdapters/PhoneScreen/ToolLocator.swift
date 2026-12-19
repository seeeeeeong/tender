import Foundation

enum ToolLocator {
    static func locate(
        _ name: String,
        preferring candidates: [String],
        searchPath: String?,
        isExecutable: (String) -> Bool
    ) -> String? {
        let fromSearchPath = (searchPath ?? "")
            .split(separator: ":")
            .map { "\($0)/\(name)" }
        return (candidates + fromSearchPath).first(where: isExecutable)
    }
}
