@testable import AutoCompApp
import Foundation
import XCTest

final class DependencyDecisionsTests: XCTestCase {
    func testDeferredDependenciesAreNotAddedToPackageManifest() throws {
        let package = try String(
            contentsOf: try packageRoot().appendingPathComponent("Package.swift"),
            encoding: .utf8
        )

        for deferredDependency in [
            "SwiftProtobuf",
            "CwlUtils",
            "Sentry",
            "GRDB",
            "Zstandard",
            "MASShortcut"
        ] {
            XCTAssertFalse(package.contains(deferredDependency), "Package.swift should not include \(deferredDependency)")
        }
    }
}
