import XCTest

final class PublicationStepContractTests: XCTestCase {
    func testPublicationStepGuardsAgainstMissingSuggestion() throws {
        let source = try String(
            contentsOf: try packageRoot().appendingPathComponent("Sources/AutoCompApp/Services/PublicationStep.swift"),
            encoding: .utf8
        )

        XCTAssertTrue(source.contains("guard let suggestion = context.suggestion else"))
        XCTAssertTrue(source.contains("return .discard(.init(kind: .other, message: \"missing-suggestion\"))"))
    }
}
