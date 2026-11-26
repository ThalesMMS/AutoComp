import AppKit
import ApplicationServices
import AutoCompCore
import Foundation


struct DocsAccessibilityOffer: Equatable {
    let processID: pid_t
    let processLaunch: Date?
    let bundleID: String
    let domain: String?
    let editingElement: AXUIElement
    let anchorFrame: CGRect?

    static func == (lhs: DocsAccessibilityOffer, rhs: DocsAccessibilityOffer) -> Bool {
        lhs.concernsSameEditor(as: rhs)
            && lhs.bundleID == rhs.bundleID
            && lhs.domain == rhs.domain
            && lhs.anchorFrame == rhs.anchorFrame
    }

    func concernsSameEditor(as other: DocsAccessibilityOffer) -> Bool {
        processID == other.processID
            && processLaunch == other.processLaunch
            && CFEqual(editingElement, other.editingElement)
    }

    static func isWarranted(bundleID: String, domain: String?, exposedText: [String?]) -> Bool {
        GoogleDocsContext.matches(bundleID: bundleID, domain: domain, appGate: .chrome)
            && isOnlyZeroWidthSpaces(exposedText.compactMap { $0 }.joined())
    }

    static func isOnlyZeroWidthSpaces(_ text: String) -> Bool {
        let zeroWidthSpace: UInt32 = 0x200B
        return !text.isEmpty && text.unicodeScalars.allSatisfy { $0.value == zeroWidthSpace }
    }
}


extension BoundedAXQuery {
    func docsApplicationNode(containing element: AXUIElement, maxHops: Int = 8) -> AXUIElement? {
        var current = element
        for _ in 0..<maxHops {
            guard let parent = self.element(kAXParentAttribute, of: current), !CFEqual(parent, current) else {
                return nil
            }
            if string(kAXSubroleAttribute, of: parent) == "AXWebApplication" {
                return strings("AXDOMClassList", of: parent).contains { $0.hasPrefix("docs-") } ? parent : nil
            }
            current = parent
        }
        return nil
    }
}


enum DocsScreenReaderSwitch {
    static let controlIdentifier = "docs-a11y-aria-enable"

    struct DocsScreenReaderSwitchError: LocalizedError, Equatable {
        enum Kind: Equatable {
            case permissionMissing
            case editorNoLongerFocused
            case notADocsDocument
            case controlMissing
            case controlAmbiguous
            case chromeRefused(Int32)
        }

        let kind: Kind

        var errorDescription: String? {
            switch kind {
            case .permissionMissing:
                return "AutoComp needs Accessibility permission to change this setting."
            case .editorNoLongerFocused:
                return "Click back into the document, then try again."
            case .notADocsDocument:
                return "This window no longer shows a Google Docs document."
            case .controlMissing:
                return "Docs didn't offer its screen reader switch here."
            case .controlAmbiguous:
                return "Docs showed more than one screen reader switch, so AutoComp left it alone."
            case .chromeRefused(let code):
                return "Chrome didn't accept the click (error \(code))."
            }
        }
    }

    @MainActor
    static func turnOn(for offer: DocsAccessibilityOffer) throws {
        guard AXIsProcessTrusted() else { throw DocsScreenReaderSwitchError(kind: .permissionMissing) }
        guard let chrome = NSRunningApplication(processIdentifier: offer.processID),
              !chrome.isTerminated,
              chrome.bundleIdentifier == offer.bundleID,
              chrome.launchDate == offer.processLaunch else {
            throw DocsScreenReaderSwitchError(kind: .editorNoLongerFocused)
        }

        let query = BoundedAXQuery(timeLimit: 0.4, maxCalls: 800, perCallTimeout: 0.02)
        let application = AXUIElementCreateApplication(offer.processID)
        func editorStillFocused() -> Bool {
            guard let focused = query.element(kAXFocusedUIElementAttribute, of: application) else { return false }
            return CFEqual(focused, offer.editingElement)
        }

        guard editorStillFocused() else { throw DocsScreenReaderSwitchError(kind: .editorNoLongerFocused) }
        guard let window = query.element(kAXFocusedWindowAttribute, of: application),
              let address = windowDocumentAddress(of: window, query: query),
              FocusSnapshotResolver.isGoogleDocsDocumentURL(address) else {
            throw DocsScreenReaderSwitchError(kind: .notADocsDocument)
        }
        guard let docsApplication = query.docsApplicationNode(containing: offer.editingElement) else {
            throw DocsScreenReaderSwitchError(kind: .controlMissing)
        }

        var candidates: [AXUIElement] = []
        for child in query.children(of: docsApplication) {
            if query.string("AXDOMIdentifier", of: child) == controlIdentifier {
                candidates.append(child)
                continue
            }
            for grandchild in query.children(of: child)
            where query.string("AXDOMIdentifier", of: grandchild) == controlIdentifier {
                candidates.append(grandchild)
            }
        }
        guard !query.isSpent else { throw DocsScreenReaderSwitchError(kind: .chromeRefused(query.lastTransportError?.rawValue ?? 0)) }
        guard let control = candidates.first else { throw DocsScreenReaderSwitchError(kind: .controlMissing) }
        guard candidates.count == 1 else { throw DocsScreenReaderSwitchError(kind: .controlAmbiguous) }

        guard editorStillFocused() else { throw DocsScreenReaderSwitchError(kind: .editorNoLongerFocused) }
        AXUIElementSetMessagingTimeout(control, 0.25)
        defer { AXUIElementSetMessagingTimeout(control, 0) }
        let status = AXUIElementPerformAction(control, kAXPressAction as CFString)
        guard status == .success else { throw DocsScreenReaderSwitchError(kind: .chromeRefused(status.rawValue)) }
        GeometryDebug.log("docs-screen-reader-switch outcome=pressed pid=\(offer.processID)")
    }

    private static func windowDocumentAddress(of window: AXUIElement, query: BoundedAXQuery) -> URL? {
        let raw = query.value(kAXDocumentAttribute, of: window)
        return (raw as? URL) ?? (raw as? String).flatMap(URL.init(string:))
    }
}
