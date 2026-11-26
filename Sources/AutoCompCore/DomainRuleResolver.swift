import Foundation

public struct DomainRuleResolver: Sendable {

    public struct Input: Sendable, Equatable {
        public var appBundleID: String
        public var activeDomain: String?

        public init(appBundleID: String, activeDomain: String?) {
            self.appBundleID = appBundleID
            self.activeDomain = activeDomain
        }
    }

    public enum EffectiveAction: Sendable, Equatable {
        case allow
        case deny(reasonKey: String)
        case manualOnly(reasonKey: String)
        case visualContextRequired(reasonKey: String)

        public var reasonKey: String? {
            switch self {
            case .allow:
                return nil
            case .deny(let key), .manualOnly(let key), .visualContextRequired(let key):
                return key
            }
        }

        public var action: DomainWebAppRuleAction {
            switch self {
            case .allow:
                return .allow
            case .deny:
                return .deny
            case .manualOnly:
                return .manualOnly
            case .visualContextRequired:
                return .visualContextRequired
            }
        }
    }

    public struct Resolution: Sendable, Equatable {
        public var input: Input
        public var matchedRule: DomainWebAppRule?
        public var effectiveAction: EffectiveAction

        public init(input: Input, matchedRule: DomainWebAppRule?, effectiveAction: EffectiveAction) {
            self.input = input
            self.matchedRule = matchedRule
            self.effectiveAction = effectiveAction
        }
    }

    public init() {}

    public func resolve(input: Input, ruleset: DomainWebAppRuleset?) -> Resolution {
        if let matched = matchingRule(input: input, ruleset: ruleset) {
            return Resolution(
                input: input,
                matchedRule: matched,
                effectiveAction: mapActionToEffectiveAction(matched.action)
            )
        }

        return Resolution(input: input, matchedRule: nil, effectiveAction: .allow)
    }

    public func resolve(
        input: Input,
        userRuleset: DomainWebAppRuleset?,
        fallbackRuleset: DomainWebAppRuleset?
    ) -> Resolution {
        if let matched = matchingRule(input: input, ruleset: userRuleset) {
            return Resolution(
                input: input,
                matchedRule: matched,
                effectiveAction: mapActionToEffectiveAction(matched.action)
            )
        }

        return resolve(input: input, ruleset: fallbackRuleset)
    }

    private func matchingRule(input: Input, ruleset: DomainWebAppRuleset?) -> DomainWebAppRule? {
        guard let host = input.activeDomain, let ruleset else {
            return nil
        }
        return DomainPatternMatcher.bestMatchingRule(forHost: host, rules: ruleset.rules)
    }

    private func mapActionToEffectiveAction(_ action: DomainWebAppRuleAction) -> EffectiveAction {
        switch action {
        case .allow:
            return .allow
        case .deny:
            return .deny(reasonKey: "domain-denied")
        case .manualOnly:
            return .manualOnly(reasonKey: "domain-manual-only")
        case .visualContextRequired:
            return .visualContextRequired(reasonKey: "domain-needs-visual-context")
        }
    }
}
