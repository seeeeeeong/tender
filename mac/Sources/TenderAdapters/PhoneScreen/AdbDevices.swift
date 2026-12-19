import TenderDomain

enum AdbDevices {
    private static let modelPrefix = "model:"

    static func phones(from output: String) -> [AttachedPhone] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.count >= 2, fields[1] == "device" else {
                return nil
            }
            let model = fields.dropFirst(2)
                .first { $0.hasPrefix(modelPrefix) }
                .map { $0.dropFirst(modelPrefix.count).replacingOccurrences(of: "_", with: " ") }
            return AttachedPhone(serial: String(fields[0]), model: model)
        }
    }
}
