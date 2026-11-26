import ApplicationServices
@testable import AutoCompApp
import XCTest

final class DocsAccessibilitySupportTests: XCTestCase {
    func testTreeActivatorWritesOnceAndTrustsOnlyTheReadBack() {
        var stored = false
        var writes = 0
        let activator = ChromeAccessibilityTreeActivator(
            write: { _ in
                writes += 1
                stored = true
            },
            read: { _ in stored }
        )
        let chrome = AXUIElementCreateApplication(1)
        let launch = Date(timeIntervalSince1970: 1_000)

        XCTAssertFalse(activator.isTreeActive(processID: 42, launchDate: launch))
        activator.activateTreeIfNeeded(processID: 42, launchDate: launch, applicationElement: chrome)
        activator.activateTreeIfNeeded(processID: 42, launchDate: launch, applicationElement: chrome)

        XCTAssertEqual(writes, 1)
        XCTAssertTrue(activator.isTreeActive(processID: 42, launchDate: launch))
        XCTAssertFalse(activator.isTreeActive(processID: 42, launchDate: Date(timeIntervalSince1970: 2_000)))
    }

    func testTreeActivatorSkipsTheWriteWhenAnotherAppAlreadyTurnedItOn() {
        var writes = 0
        let activator = ChromeAccessibilityTreeActivator(write: { _ in writes += 1 }, read: { _ in true })

        activator.activateTreeIfNeeded(processID: 7, launchDate: nil, applicationElement: AXUIElementCreateApplication(1))

        XCTAssertEqual(writes, 0)
        XCTAssertTrue(activator.isTreeActive(processID: 7, launchDate: nil))
    }

    func testTreeActivatorBacksOffWhileChromeIgnoresTheRequest() {
        var now = Date(timeIntervalSince1970: 0)
        var writes = 0
        let activator = ChromeAccessibilityTreeActivator(
            firstRetryDelay: 2,
            maxRetryDelay: 30,
            clock: { now },
            write: { _ in writes += 1 },
            read: { _ in false }
        )
        let chrome = AXUIElementCreateApplication(1)

        activator.activateTreeIfNeeded(processID: 9, launchDate: nil, applicationElement: chrome)
        XCTAssertEqual(writes, 1)

        now = now.addingTimeInterval(1.9)
        activator.activateTreeIfNeeded(processID: 9, launchDate: nil, applicationElement: chrome)
        XCTAssertEqual(writes, 1, "retry waits for the first delay")

        now = now.addingTimeInterval(0.2)
        activator.activateTreeIfNeeded(processID: 9, launchDate: nil, applicationElement: chrome)
        XCTAssertEqual(writes, 2)

        now = now.addingTimeInterval(3)
        activator.activateTreeIfNeeded(processID: 9, launchDate: nil, applicationElement: chrome)
        XCTAssertEqual(writes, 2, "second delay doubles to 4 s")

        now = now.addingTimeInterval(1.1)
        activator.activateTreeIfNeeded(processID: 9, launchDate: nil, applicationElement: chrome)
        XCTAssertEqual(writes, 3)
        XCTAssertFalse(activator.isTreeActive(processID: 9, launchDate: nil))
    }

    func testOfferIsWarrantedOnlyForChromeDocsShowingPlaceholderCharacters() {
        XCTAssertTrue(DocsAccessibilityOffer.isWarranted(
            bundleID: "com.google.Chrome",
            domain: "docs.google.com",
            exposedText: ["\u{200B}\u{200B}", nil, "\u{200B}"]
        ))
        XCTAssertFalse(DocsAccessibilityOffer.isWarranted(
            bundleID: "com.google.Chrome",
            domain: "docs.google.com",
            exposedText: ["Meeting notes\u{200B}"]
        ))
        XCTAssertFalse(DocsAccessibilityOffer.isWarranted(
            bundleID: "com.google.Chrome",
            domain: "docs.google.com",
            exposedText: [nil, ""]
        ))
        XCTAssertFalse(DocsAccessibilityOffer.isWarranted(
            bundleID: "com.google.Chrome",
            domain: "docs.google.com/presentation",
            exposedText: ["\u{200B}"]
        ))
        XCTAssertFalse(DocsAccessibilityOffer.isWarranted(
            bundleID: "org.mozilla.firefox",
            domain: "docs.google.com",
            exposedText: ["\u{200B}"]
        ))
    }

    func testCursorFrameMustBeAThinBarInsideTheEditor() {
        let editor = CGRect(x: 400, y: 150, width: 900, height: 1_000)
        XCTAssertTrue(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 640, y: 512, width: 0, height: 19), inside: editor))
        XCTAssertTrue(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 640, y: 512, width: 2, height: 19), inside: editor))
        XCTAssertFalse(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 0, y: 300, width: 1, height: 1), inside: editor))
        XCTAssertFalse(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 640, y: 1_160, width: 2, height: 19), inside: editor))
        XCTAssertFalse(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 640, y: 512, width: 30, height: 19), inside: editor))
        XCTAssertFalse(DocsEditorCursorLocator.isDrawableCursor(CGRect(x: 640, y: 512, width: 2, height: 19), inside: .zero))
    }

    func testDocsDocumentURLRecognition() {
        XCTAssertTrue(FocusSnapshotResolver.isGoogleDocsDocumentURL(URL(string: "https://docs.google.com/document/d/xyz/edit#heading=h.1")!))
        XCTAssertFalse(FocusSnapshotResolver.isGoogleDocsDocumentURL(URL(string: "https://docs.google.com/spreadsheets/d/xyz/edit")!))
        XCTAssertFalse(FocusSnapshotResolver.isGoogleDocsDocumentURL(URL(string: "https://docs.google.com.attacker.test/document/d/xyz")!))
        XCTAssertFalse(FocusSnapshotResolver.isGoogleDocsDocumentURL(URL(string: "file:///docs.google.com/document")!))
    }
}
