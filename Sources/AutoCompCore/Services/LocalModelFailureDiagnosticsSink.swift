import Foundation

public actor LocalModelFailureDiagnosticsSink {
    public static let shared = LocalModelFailureDiagnosticsSink()

    public struct Snapshot: Equatable, Sendable {
        public let recordedAt: Date
        public let errorDescription: String

        public init(recordedAt: Date, errorDescription: String) {
            self.recordedAt = recordedAt
            self.errorDescription = errorDescription
        }
    }

    private var snapshot: Snapshot?

    public init() {}

    public func record(error: Error) {
        snapshot = Snapshot(
            recordedAt: Date(),
            errorDescription: (error as? LocalizedError)?.errorDescription ?? String(describing: error)
        )
    }

    public func consumeSnapshot() -> Snapshot? {
        defer { snapshot = nil }
        return snapshot
    }

    public func peekSnapshot() -> Snapshot? {
        snapshot
    }
}
