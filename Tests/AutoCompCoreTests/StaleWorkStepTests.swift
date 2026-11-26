import XCTest
@testable import AutoCompCore

final class StaleWorkStepTests: XCTestCase {
    func testContinuesWhenNotCancelledAndCurrent() async {
        let requestId = UUID()
        var context = SuggestionPipeline.RequestContext(requestId: requestId)
        let step = SuggestionPipeline.StaleWorkStep<String>(isCurrent: { $0 == requestId })

        let outcome = await step.handle(context: &context)

        XCTAssertEqual(outcome, .continue)
    }

    func testDiscardsWhenNotCurrent() async {
        let requestId = UUID()
        var context = SuggestionPipeline.RequestContext(requestId: requestId)
        let step = SuggestionPipeline.StaleWorkStep<String>(isCurrent: { _ in false })

        let outcome = await step.handle(context: &context)

        XCTAssertEqual(outcome, .discard(.stale))
    }

    func testDiscardsWhenCancelled() async {
        let requestId = UUID()
        let step = SuggestionPipeline.StaleWorkStep<String>(isCurrent: { $0 == requestId })

        let outcome: SuggestionPipeline.Outcome<String> = await Task {
            var context = SuggestionPipeline.RequestContext(requestId: requestId)
            return await step.handle(context: &context)
        }.value

        XCTAssertEqual(outcome, .continue)

        let cancellationTask = Task<SuggestionPipeline.Outcome<String>, Never> {
            var context = SuggestionPipeline.RequestContext(requestId: requestId)
            return await step.handle(context: &context)
        }
        cancellationTask.cancel()
        let cancellationOutcome = await cancellationTask.value
        XCTAssertEqual(cancellationOutcome, .discard(.cancelled))
    }
}
