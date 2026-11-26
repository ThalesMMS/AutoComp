import AutoCompCore
import Foundation

@MainActor
struct PublicationStep: SuggestionPipeline.Step {
    typealias Payload = Suggestion

    private let publisher: SuggestionPublicationController
    private let publishContextProvider: @Sendable () -> PublicationContext?

    struct PublicationContext: Sendable {
        let textContext: TextContext
        let displayMode: SuggestionDisplayMode
        let collectionAllowed: Bool
    }

    init(
        publisher: SuggestionPublicationController,
        publishContextProvider: @escaping @Sendable () -> PublicationContext?
    ) {
        self.publisher = publisher
        self.publishContextProvider = publishContextProvider
    }

    func handle(context: inout SuggestionPipeline.RequestContext) async -> SuggestionPipeline.Outcome<Suggestion> {
        guard let publicationContext = publishContextProvider() else {
            return .discard(.init(kind: .stale, message: "missing-publication-context"))
        }

        guard let suggestion = context.suggestion else {
            return .discard(.init(kind: .other, message: "missing-suggestion"))
        }

        let result = publisher.publish(
            suggestion,
            context: publicationContext.textContext,
            displayMode: publicationContext.displayMode,
            collectionAllowed: publicationContext.collectionAllowed
        )

        if let published = result.publishedSuggestion {
            return .publish(published)
        }

        return .discard(.init(kind: .ineligible, message: "publication-rejected"))
    }
}
