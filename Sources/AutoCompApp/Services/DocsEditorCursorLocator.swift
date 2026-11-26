import ApplicationServices
import AutoCompCore
import Foundation

struct DocsCursorFix: Equatable {
    let cursorFrame: CGRect
    let editorFrame: CGRect
}

enum DocsEditorCursorLocator {
    static let editorAreaIdentifier = "docs-editor-container"
    static let localCursorIdentifier = "kix-current-user-cursor-caret"

    private static let maxEditorNodes = 400

    static func locate(editingElement: AXUIElement, expectedSelection: NSRange?) -> DocsCursorFix? {
        let query = BoundedAXQuery(timeLimit: 0.1, maxCalls: 1_500, perCallTimeout: 0.012)
        let outcome = search(editingElement: editingElement, expectedSelection: expectedSelection, query: query)
        switch outcome {
        case .found(let fix):
            GeometryDebug.log("docs-cursor-locator outcome=found calls=\(query.calls) cursor=\(fix.cursorFrame)")
            return fix
        case .skipped(let why):
            GeometryDebug.log("docs-cursor-locator outcome=skipped why=\(why) calls=\(query.calls) spent=\(query.isSpent)")
            return nil
        }
    }

    private enum Outcome {
        case found(DocsCursorFix)
        case skipped(String)
    }

    private static func search(
        editingElement: AXUIElement,
        expectedSelection: NSRange?,
        query: BoundedAXQuery
    ) -> Outcome {
        guard let expectedSelection, expectedSelection.length == 0 else {
            return .skipped("selection-not-collapsed")
        }
        guard let docsApplication = query.docsApplicationNode(containing: editingElement) else {
            return .skipped("docs-application-not-found")
        }
        guard let editorArea = query.children(of: docsApplication).first(where: {
            query.string("AXDOMIdentifier", of: $0) == editorAreaIdentifier
        }), let editorFrame = query.frame(of: editorArea) else {
            return .skipped("editor-area-not-found")
        }

        let visibleCursors = cursorElements(under: editorArea, query: query).compactMap { cursor -> CGRect? in
            guard query.flag("AXHidden", of: cursor) != true,
                  let frame = query.frame(of: cursor),
                  isDrawableCursor(frame, inside: editorFrame) else {
                return nil
            }
            return frame
        }
        guard !query.isSpent else { return .skipped("query-limit-reached") }
        guard visibleCursors.count == 1, let cursorFrame = visibleCursors.first else {
            return .skipped("visible-cursor-count-\(visibleCursors.count)")
        }
        guard query.selection(of: editingElement) == expectedSelection, !query.isSpent else {
            return .skipped("selection-moved")
        }
        return .found(DocsCursorFix(cursorFrame: cursorFrame, editorFrame: editorFrame))
    }

    private static func cursorElements(under editorArea: AXUIElement, query: BoundedAXQuery) -> [AXUIElement] {
        var pending = [editorArea]
        var inspected = 0
        var matches: [AXUIElement] = []
        while !pending.isEmpty, inspected < maxEditorNodes, !query.isSpent {
            let node = pending.removeFirst()
            inspected += 1
            if query.string("AXDOMIdentifier", of: node) == localCursorIdentifier {
                matches.append(node)
                continue
            }
            pending.append(contentsOf: query.children(of: node))
        }
        return matches
    }

    static func isDrawableCursor(_ frame: CGRect, inside editorFrame: CGRect) -> Bool {
        guard !editorFrame.isEmpty,
              (0...4).contains(frame.width),
              (8...80).contains(frame.height) else {
            return false
        }
        return frame.minX >= editorFrame.minX && frame.maxX <= editorFrame.maxX
            && frame.minY >= editorFrame.minY && frame.maxY <= editorFrame.maxY
    }
}

extension TextContext {
    var hasPaintedDocsCursor: Bool {
        GoogleDocsContext.matches(bundleID: app.bundleID, domain: domain)
            && caretRect != nil
            && caretGeometryQuality == .directCaret
            && caretGeometryProvenance == .webAccessibilityBridge
    }
}
