@testable import AutoCompApp
import Foundation
import XCTest

final class ShortcutRecordingDecisionTests: XCTestCase {
    func testSettingsUsesInternalRecorderAndPackageDoesNotAddMASShortcut() throws {
        let root = try packageRoot()
        let settingsSource = try settingsSourceContents(packageRoot: root)
        let package = try String(
            contentsOf: root.appendingPathComponent("Package.swift"),
            encoding: .utf8
        )

        XCTAssertTrue(settingsSource.contains("ShortcutRecorderButton"))
        XCTAssertTrue(settingsSource.contains("ShortcutCaptureView: NSViewRepresentable"))
        XCTAssertTrue(settingsSource.contains("KeyboardShortcutBinding(event: event, trigger: .keyDown)"))
        XCTAssertTrue(settingsSource.contains("KeyboardShortcutBinding(event: event, trigger: .flagsChanged)"))
        XCTAssertFalse(package.contains("MASShortcut"))
    }
}
