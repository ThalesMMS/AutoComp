import Foundation

extension SuggestionPipeline {
    public struct StaleWorkStep<Payload: Sendable & Equatable>: Step {
        public typealias IsCurrent = @Sendable (_ requestId: UUID) -> Bool

        private let isCurrent: IsCurrent
        private let shouldDiscardOnCancel: Bool

        public init(isCurrent: @escaping IsCurrent, shouldDiscardOnCancel: Bool = true) {
            self.isCurrent = isCurrent
            self.shouldDiscardOnCancel = shouldDiscardOnCancel
        }

        public func handle(context: inout SuggestionPipeline.RequestContext) async -> SuggestionPipeline.Outcome<Payload> {
            if shouldDiscardOnCancel, Task.isCancelled {
                return .discard(.cancelled)
            }

            guard isCurrent(context.requestId) else {
                return .discard(.stale)
            }

            return .continue
        }
    }
}
