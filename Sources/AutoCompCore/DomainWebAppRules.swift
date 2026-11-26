import Foundation

public enum DomainWebAppRuleAction: String, Codable, Sendable {
    case allow

    case deny

    case manualOnly

    case visualContextRequired
}

public struct DomainWebAppRule: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var isEnabled: Bool

    public var pattern: DomainPattern

    public var presetId: String?

    public var action: DomainWebAppRuleAction

    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        isEnabled: Bool = true,
        pattern: DomainPattern,
        presetId: String? = nil,
        action: DomainWebAppRuleAction,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.isEnabled = isEnabled
        self.pattern = pattern
        self.presetId = presetId
        self.action = action
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct DomainWebAppRuleset: Codable, Sendable, Equatable {
    public static let currentSchemaVersion: Int = 1

    public var schemaVersion: Int
    public var rules: [DomainWebAppRule]

    public init(schemaVersion: Int = DomainWebAppRuleset.currentSchemaVersion, rules: [DomainWebAppRule]) {
        self.schemaVersion = schemaVersion
        self.rules = rules
    }
}

public struct DomainWebAppRules: Codable, Sendable, Equatable {
    public var ruleset: DomainWebAppRuleset

    public init(ruleset: DomainWebAppRuleset = DomainWebAppRuleset(rules: [])) {
        self.ruleset = ruleset
    }
}

public extension DomainWebAppRuleset {
    static let autocompleteProductionDefaults = DomainWebAppRuleset(rules: [
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000001")!,
            pattern: .exactHost("mail.google.com"),
            action: .deny,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000002")!,
            pattern: .exactHost("outlook.office.com"),
            action: .deny,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000003")!,
            pattern: .exactHost("outlook.live.com"),
            action: .deny,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000006")!,
            pattern: .exactHost("docs.google.com"),
            action: .allow,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000004")!,
            pattern: .exactHost("sheets.google.com"),
            action: .manualOnly,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        ),
        DomainWebAppRule(
            id: UUID(uuidString: "21000000-0000-0000-0000-000000000005")!,
            pattern: .exactHost("slides.google.com"),
            action: .manualOnly,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    ])
}
