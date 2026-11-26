import Foundation

private let pasteboardLogger = AutoCompLogger(category: "pasteboard")

struct PasteboardTransaction: Sendable {
    let recoveryID: String
    let previousItems: [PreservedPasteboardItem]?

    init(
        recoveryID: String = UUID().uuidString,
        previousItems: [PreservedPasteboardItem]?
    ) {
        self.recoveryID = recoveryID
        self.previousItems = previousItems
    }

    static func begin(using pasteboard: AcceptancePasteboard) -> PasteboardTransaction {
        PasteboardTransaction(previousItems: pasteboard.preservedItems())
    }

    func writeTemporaryString(_ text: String, to pasteboard: AcceptancePasteboard, includeRecoveryMarker: Bool) {
        pasteboard.clearContents()
        pasteboard.setString(text, recoveryMarkerID: includeRecoveryMarker ? recoveryID : nil)
    }

    func restore(using pasteboard: AcceptancePasteboard, recoveryStore: PasteboardInsertionRecoveryStore?) {
        if let recoveryStore {
            guard pasteboard.containsRecoveryMarker(id: recoveryID) else {
                try? recoveryStore.delete(matchingID: recoveryID)
                pasteboardLogger.info("pasteboard-restore skipped reason=marker-mismatch")
                return
            }
        }

        pasteboard.clearContents()
        if let previousItems {
            pasteboard.writeItems(previousItems)
        }
        if let recoveryStore {
            try? recoveryStore.delete(matchingID: recoveryID)
        }

        pasteboardLogger.info("pasteboard-restore restored")
    }
}
