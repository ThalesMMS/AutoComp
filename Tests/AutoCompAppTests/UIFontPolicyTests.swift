@testable import AutoCompApp
import Foundation
import XCTest

final class UIFontPolicyTests: XCTestCase {
    func testInlineDebugAndPromptFontPolicyIsReflectedInSource() throws {
        let root = try packageRoot()
        let overlayStyleSource = try String(
            contentsOf: root.appendingPathComponent("Sources/AutoCompApp/Services/OverlayTextStyleResolvers.swift"),
            encoding: .utf8
        )
        let axHelperSource = try String(
            contentsOf: root.appendingPathComponent("Sources/AutoCompApp/Services/AXHelper.swift"),
            encoding: .utf8
        )
        let focusDebugSource = try String(
            contentsOf: root.appendingPathComponent("Sources/AutoCompApp/Services/FocusDebugOverlayController.swift"),
            encoding: .utf8
        )
        let settingsSource = try settingsSourceContents(packageRoot: root)

        XCTAssertTrue(axHelperSource.contains("AXAttributedStringForRange"))
        XCTAssertTrue(overlayStyleSource.contains("case axAttributedString"))
        XCTAssertTrue(overlayStyleSource.contains("case caretHeightFallback"))
        XCTAssertTrue(overlayStyleSource.contains("case appProfileFallback"))
        XCTAssertTrue(overlayStyleSource.contains("case systemDefault"))
        XCTAssertTrue(focusDebugSource.contains("design: .monospaced"))
        XCTAssertTrue(settingsSource.contains(".font(.system(.caption, design: .monospaced))"))
    }

    func testPackageDoesNotBundleFontAssets() throws {
        let root = try packageRoot()
        let fontExtensions: Set<String> = ["ttf", "otf", "woff", "woff2"]
        var fontAssetPaths: [String] = []

        let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsPackageDescendants]
        )

        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent == ".build" || url.lastPathComponent == "dist" {
                enumerator?.skipDescendants()
                continue
            }

            if fontExtensions.contains(url.pathExtension.lowercased()) {
                fontAssetPaths.append(url.path)
            }
        }

        XCTAssertTrue(fontAssetPaths.isEmpty, "Unexpected bundled font assets: \(fontAssetPaths)")
    }
}
