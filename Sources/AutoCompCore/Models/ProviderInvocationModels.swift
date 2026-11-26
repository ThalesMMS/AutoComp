import Foundation

public enum ProviderInvocation {
    public struct Request: Sendable, Equatable {
        public let context: TextContext
        public let privacySettings: PrivacySettings
        public let visualContext: VisualContextSnapshot?
        public let clipboardContext: ClipboardContextSnapshot?
        public let personalizationSamples: [PersonalizationSample]
        public let options: CompletionOptions

        public init(
            context: TextContext,
            privacySettings: PrivacySettings = PrivacySettings(),
            visualContext: VisualContextSnapshot? = nil,
            clipboardContext: ClipboardContextSnapshot? = nil,
            personalizationSamples: [PersonalizationSample] = [],
            options: CompletionOptions = CompletionOptions()
        ) {
            self.context = context
            self.privacySettings = privacySettings
            self.visualContext = visualContext
            self.clipboardContext = clipboardContext
            self.personalizationSamples = personalizationSamples
            self.options = options
        }
    }

    public struct Response: Sendable, Equatable {
        public let suggestions: [Suggestion]

        public init(suggestions: [Suggestion]) {
            self.suggestions = suggestions
        }

        public var firstSuggestion: Suggestion? { suggestions.first }
        public var isEmpty: Bool { suggestions.isEmpty }
    }
}
