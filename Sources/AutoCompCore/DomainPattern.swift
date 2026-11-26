import Foundation

public struct DomainPattern: Codable, Sendable, Hashable, Equatable {
    public enum Kind: String, Codable, Sendable {
        case exact
        case subdomainWildcard
        case any
    }

    public var kind: Kind
    public var value: String

    public init(kind: Kind, value: String) {
        self.kind = kind
        self.value = value
    }

    public static func exactHost(_ host: String) -> DomainPattern {
        DomainPattern(kind: .exact, value: host.lowercased())
    }

    public static func wildcardSubdomains(_ baseHost: String) -> DomainPattern {
        DomainPattern(kind: .subdomainWildcard, value: baseHost.lowercased())
    }

    public static var any: DomainPattern {
        DomainPattern(kind: .any, value: "*")
    }

    public init?(rawString: String) {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed == "*" {
            self.kind = .any
            self.value = "*"
            return
        }

        let lowercased = trimmed.lowercased()
        if lowercased.hasPrefix("*.") {
            let host = String(lowercased.dropFirst(2))
            self.kind = .subdomainWildcard
            self.value = host
        } else {
            self.kind = .exact
            self.value = lowercased
        }
    }

    public var rawString: String {
        switch kind {
        case .any:
            return "*"
        case .exact:
            return value
        case .subdomainWildcard:
            return "*.\(value)"
        }
    }
}
