@testable import AutoCompCore
import XCTest

final class CompletionDiagnosticsLogTests: XCTestCase {
    func testSuffixHandlingIsReportedBeforeStopSequences() {
        let request = makeRequest(after: "world", stopSequences: ["world"])

        XCTAssertEqual(
            CompletionDiagnosticsLog.emptySuggestionStage(rawText: "world", request: request),
            "suffix-overlap-removed-all"
        )
    }

    func testStopSequenceStageWhenSuffixKeepsText() {
        let request = makeRequest(after: nil, stopSequences: ["hello"])

        XCTAssertEqual(
            CompletionDiagnosticsLog.emptySuggestionStage(rawText: "hello", request: request),
            "stop-sequence-removed-all"
        )
    }

    func testBlankModelOutputIsModelEmpty() {
        XCTAssertEqual(
            CompletionDiagnosticsLog.emptySuggestionStage(rawText: " \n", request: makeRequest(after: nil, stopSequences: [])),
            "model-empty"
        )
    }

    private func makeRequest(after: String?, stopSequences: [String]) -> CompletionRequest {
        CompletionRequest(
            contextID: UUID(),
            app: AppIdentity(bundleID: "com.apple.TextEdit", displayName: "TextEdit", processID: 1),
            domain: nil,
            prompt: "prompt",
            truncatedTextBeforeCursor: "Hello ",
            truncatedTextAfterCursor: after,
            allowedCaptureSources: [.accessibility],
            model: "model",
            maxTokens: 16,
            temperature: 0,
            stopSequences: stopSequences,
            promptEchoCandidates: []
        )
    }
}
