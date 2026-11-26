import Foundation

public enum CompletionDiagnosticsLog {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var sink: (@Sendable (String) -> Void)?

    public static func setSink(_ newSink: (@Sendable (String) -> Void)?) {
        lock.lock()
        sink = newSink
        lock.unlock()
    }

    static func log(_ message: @autoclosure () -> String) {
        lock.lock()
        let current = sink
        lock.unlock()
        current?(message())
    }

    static func emptySuggestionStage(rawText: String, request: CompletionRequest) -> String {
        if rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "model-empty"
        }
        let withoutSuffix = SuggestionTextNormalizer.normalize(
            rawText: rawText,
            precedingText: request.truncatedTextBeforeCursor,
            trailingText: nil,
            promptEchoCandidates: request.promptEchoCandidates
        )
        if withoutSuffix.isEmpty {
            return "cleanup-removed-all"
        }
        let withSuffix = SuggestionTextNormalizer.normalize(
            rawText: rawText,
            precedingText: request.truncatedTextBeforeCursor,
            trailingText: request.truncatedTextAfterCursor,
            promptEchoCandidates: request.promptEchoCandidates
        )
        if withSuffix.isEmpty {
            return "suffix-overlap-removed-all"
        }
        return "stop-sequence-removed-all"
    }
}
