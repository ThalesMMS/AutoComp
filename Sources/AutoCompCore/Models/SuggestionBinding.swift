import CoreGraphics
import Foundation

extension SuggestionContextFingerprint {
    public static func from(textContext: TextContext) -> SuggestionContextFingerprint {
        let prefix = textContext.textBeforeCursor
        let suffix = textContext.textAfterCursor ?? ""

        return SuggestionContextFingerprint(
            prefixHash: Self.fnv1a64(prefix),
            prefixLength: prefix.count,
            suffixHash: Self.fnv1a64(suffix),
            suffixLength: suffix.count,
            selectedRange: textContext.selectedRange,
            domain: textContext.domain
        )
    }

    public static func isSafeMatch(
        baseline: SuggestionContextFingerprint,
        current: SuggestionContextFingerprint,
        maxPrefixLengthDelta: Int,
        maxSuffixLengthDelta: Int
    ) -> Bool {
        if let baselineDomain = baseline.domain,
           let currentDomain = current.domain,
           baselineDomain != currentDomain {
            return false
        }

        if baseline.selectedRange?.location != current.selectedRange?.location {
            return false
        }
        if baseline.selectedRange?.length != current.selectedRange?.length {
            return false
        }

        if baseline.prefixHash != current.prefixHash {
            return false
        }
        if baseline.suffixHash != current.suffixHash {
            return false
        }

        if abs(baseline.prefixLength - current.prefixLength) > maxPrefixLengthDelta {
            return false
        }
        if abs(baseline.suffixLength - current.suffixLength) > maxSuffixLengthDelta {
            return false
        }

        return true
    }

    private static func fnv1a64(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        let prime: UInt64 = 0x100000001b3

        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= prime
        }

        return hash
    }
}


public struct SuggestionBinding: Equatable, Sendable {
    public static let defaultFreshnessWindow: TimeInterval = 12

    public let stableFieldIdentity: StableFieldIdentity?
    public let focusedElementID: String?
    public let contextFingerprint: SuggestionContextFingerprint?
    public let caretSnapshot: SuggestionCaretSnapshot?
    public let generatedAt: Date

    public init(
        stableFieldIdentity: StableFieldIdentity?,
        focusedElementID: String?,
        contextFingerprint: SuggestionContextFingerprint?,
        caretSnapshot: SuggestionCaretSnapshot?,
        generatedAt: Date
    ) {
        self.stableFieldIdentity = stableFieldIdentity
        self.focusedElementID = focusedElementID
        self.contextFingerprint = contextFingerprint
        self.caretSnapshot = caretSnapshot
        self.generatedAt = generatedAt
    }

    public func isStale(now: Date = Date(), freshnessWindow: TimeInterval = Self.defaultFreshnessWindow) -> Bool {
        now.timeIntervalSince(generatedAt) > freshnessWindow
    }

    public static func from(textContext: TextContext, now: Date = Date()) -> SuggestionBinding {
        SuggestionBinding(
            stableFieldIdentity: textContext.stableFieldIdentity,
            focusedElementID: textContext.focusedElementID,
            contextFingerprint: SuggestionContextFingerprint.from(textContext: textContext),
            caretSnapshot: SuggestionCaretSnapshot.from(textContext: textContext),
            generatedAt: now
        )
    }
}

public struct SuggestionContextFingerprint: Equatable, Sendable {
    public let prefixHash: UInt64
    public let prefixLength: Int

    public let suffixHash: UInt64
    public let suffixLength: Int

    public let selectedRange: NSRange?
    public let domain: String?

    public init(
        prefixHash: UInt64,
        prefixLength: Int,
        suffixHash: UInt64,
        suffixLength: Int,
        selectedRange: NSRange?,
        domain: String?
    ) {
        self.prefixHash = prefixHash
        self.prefixLength = prefixLength
        self.suffixHash = suffixHash
        self.suffixLength = suffixLength
        self.selectedRange = selectedRange
        self.domain = domain
    }
}

public struct SuggestionCaretSnapshot: Equatable, Sendable {
    public let caretRect: CGRect?
    public let focusedElementRect: CGRect?
    public let quality: CaretGeometryQuality

    public init(
        caretRect: CGRect?,
        focusedElementRect: CGRect?,
        quality: CaretGeometryQuality
    ) {
        self.caretRect = caretRect
        self.focusedElementRect = focusedElementRect
        self.quality = quality
    }

    public static func from(textContext: TextContext) -> SuggestionCaretSnapshot {
        SuggestionCaretSnapshot(
            caretRect: textContext.caretRect,
            focusedElementRect: textContext.focusedElementRect,
            quality: textContext.caretGeometryQuality
        )
    }
}
