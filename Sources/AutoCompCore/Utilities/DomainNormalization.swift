import Foundation

public enum DomainNormalization {
    public static func canonicalDomainString(from input: String) -> String? {
        let normalized = canonicalDomainStringAllowingEmpty(from: input)
        return normalized.isEmpty ? nil : normalized
    }

    public static func canonicalDomainStringAllowingEmpty(from input: String) -> String {
        var normalized = input
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if normalized.hasPrefix("https://") {
            normalized.removeFirst("https://".count)
        } else if normalized.hasPrefix("http://") {
            normalized.removeFirst("http://".count)
        }

        if let fragmentIndex = normalized.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            normalized = String(normalized[..<fragmentIndex])
        }

        return normalized.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    public static func specificityCandidates(for input: String) -> [String] {
        guard let canonical = canonicalDomainString(from: input) else {
            return []
        }
        return specificityCandidates(forCanonicalDomainString: canonical)
    }

    public static func specificityCandidates(forCanonicalDomainString canonical: String) -> [String] {
        let components = canonical.split(separator: "/").map(String.init)
        guard components.count > 1 else {
            return [canonical]
        }

        var candidates: [String] = []
        for count in stride(from: components.count, through: 1, by: -1) {
            candidates.append(components.prefix(count).joined(separator: "/"))
        }
        return candidates
    }
}
