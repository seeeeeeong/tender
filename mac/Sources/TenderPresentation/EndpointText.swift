import Foundation
import TenderDomain

public enum EndpointText {
    public static func text(for endpoint: ViewerEndpoint) -> String {
        guard endpoint.port != ViewerEndpoint.defaultPort else {
            return endpoint.host
        }
        let host = endpoint.host.contains(":") ? "[\(endpoint.host)]" : endpoint.host
        return "\(host):\(endpoint.port)"
    }

    public static func endpoint(from text: String) -> ViewerEndpoint? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else {
            return nil
        }
        if trimmed.hasPrefix("[") {
            return bracketed(trimmed)
        }
        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return ViewerEndpoint(host: trimmed)
        }
        guard !parts[0].isEmpty, let port = validPort(parts[1]) else {
            return nil
        }
        return ViewerEndpoint(host: String(parts[0]), port: port)
    }

    private static func bracketed(_ text: String) -> ViewerEndpoint? {
        guard let close = text.firstIndex(of: "]") else {
            return nil
        }
        let host = String(text[text.index(after: text.startIndex)..<close])
        let rest = text[text.index(after: close)...]
        guard !host.isEmpty else {
            return nil
        }
        if rest.isEmpty {
            return ViewerEndpoint(host: host)
        }
        guard rest.hasPrefix(":"), let port = validPort(rest.dropFirst()) else {
            return nil
        }
        return ViewerEndpoint(host: host, port: port)
    }

    private static func validPort(_ text: Substring) -> UInt16? {
        guard let port = UInt16(text), port > 0 else {
            return nil
        }
        return port
    }
}
