import Foundation

final class GoogleDocsSelectionCorrector: @unchecked Sendable {
    static let shared = GoogleDocsSelectionCorrector()

    struct Correction: Equatable {
        let range: NSRange
        let offset: Int
    }

    private struct WindowIdentity: Equatable {
        let processID: Int32
        let documentID: String?
        let leadingText: String
    }

    private struct State {
        let window: WindowIdentity
        let text: String
        let reported: NSRange
        let offset: Int?
        var latest: NSRange
        var carets: [Int]
        var ambiguousText: String?

        init(window: WindowIdentity, text: String, reported: NSRange, offset: Int?) {
            self.window = window
            self.text = text
            self.reported = reported
            self.offset = offset
            self.latest = reported
            self.carets = [reported.location]
        }

        var latestMove: Int {
            carets.count < 2 ? 0 : carets[carets.count - 1] - carets[carets.count - 2]
        }

        func recentMovesAddUp(to change: Int) -> Bool {
            var total = 0
            var index = carets.count - 1
            while total != change, index > 0 {
                let move = carets[index] - carets[index - 1]
                guard move != 0, (move > 0) == (change > 0), abs(total + move) <= abs(change) else {
                    return false
                }
                total += move
                index -= 1
            }
            return total == change
        }

        mutating func record(_ caret: NSRange) {
            if caret.location != latest.location {
                carets.append(caret.location)
                if carets.count > State.maximumCarets {
                    carets.removeSubrange(1...(carets.count - State.maximumCarets))
                }
            }
            latest = caret
        }

        private static let maximumCarets = 16
    }

    static let maximumOffset = 400
    private static let windowIdentityLength = 32

    private let lock = NSLock()
    private var state: State?

    func reset() {
        lock.lock()
        state = nil
        lock.unlock()
    }

    func correct(reported: NSRange, text: String, processID: Int32, documentID: String? = nil) -> Correction {
        let window = WindowIdentity(
            processID: processID,
            documentID: documentID,
            leadingText: String(text.prefix(Self.windowIdentityLength))
        )
        let length = (text as NSString).length
        lock.lock()
        defer { lock.unlock() }

        guard documentID != nil else {
            state = nil
            Self.trace("no-document", reported: reported, baseline: nil, length: length, baselineLength: nil, offset: nil, result: reported.location)
            return Correction(range: reported, offset: 0)
        }

        let previous = state.flatMap { $0.window == window ? $0 : nil }
        let (action, correction) = resolve(previous: previous, window: window, reported: reported, text: text, length: length)
        Self.trace(
            action,
            reported: reported,
            baseline: previous?.reported,
            length: length,
            baselineLength: previous.map { ($0.text as NSString).length },
            offset: state?.offset,
            result: correction.range.location
        )
        return correction
    }

    private func resolve(
        previous: State?,
        window: WindowIdentity,
        reported: NSRange,
        text: String,
        length: Int
    ) -> (String, Correction) {
        guard let previous else {
            state = State(window: window, text: text, reported: reported, offset: nil)
            return ("new-window", apply(nil, to: reported, length: length))
        }
        let offset = previous.offset
        if previous.text == text {
            state?.record(reported)
            return ("same-text", apply(offset, to: reported, length: length))
        }
        guard reported.length == 0, let edit = Self.editRange(old: previous.text, new: text) else {
            return ("pending-selection", apply(offset, to: reported, length: length))
        }
        if previous.latest.length != 0 {
            state = State(window: window, text: text, reported: reported, offset: offset)
            return ("selection-replaced", apply(offset, to: reported, length: length))
        }
        let lengthChange = length - (previous.text as NSString).length

        if reported.location != previous.latest.location {
            var caret: Int?
            if let offset, previous.ambiguousText == text {
                return commit(caret: reported.location + offset, reported: reported, window: window, text: text, length: length, previousOffset: offset, action: "ambiguous-edit-settled")
            }
            if let offset {
                caret = [previous.latest.location + offset + lengthChange, reported.location + offset]
                    .first { edit.contains($0) }
            }
            caret = caret ?? Self.editedCaret(old: previous.text, new: text, hint: reported.location + (offset ?? 0))
            return commit(caret: caret, reported: reported, window: window, text: text, length: length, previousOffset: offset)
        }

        guard let offset else {
            if let caret = Self.editedCaret(old: previous.text, new: text, hint: reported.location),
               abs(caret - reported.location) <= Self.maximumOffset {
                if previous.carets.count == 1 {
                    return ("text-before-caret", Correction(range: NSRange(location: caret, length: 0), offset: caret - reported.location))
                }
                state = State(window: window, text: text, reported: reported, offset: nil)
                return ("uncalibrated-edit", Correction(range: NSRange(location: caret, length: 0), offset: caret - reported.location))
            }
            return ("pending", apply(nil, to: reported, length: length))
        }
        let textFirst = reported.location + offset + lengthChange
        let caretFirst = reported.location + offset
        let fitsTextFirst = edit.contains(textFirst)
        let fitsCaretFirst = edit.contains(caretFirst)
        if fitsTextFirst, !fitsCaretFirst {
            return ("text-before-caret", Correction(range: NSRange(location: textFirst, length: 0), offset: textFirst - reported.location))
        }
        if !fitsTextFirst {
            let caretFirstFromMove = reported.location - previous.latestMove + offset + lengthChange
            if previous.latestMove != 0, edit.contains(caretFirstFromMove) {
                return commit(caret: caretFirstFromMove, reported: reported, window: window, text: text, length: length, previousOffset: offset, action: "caret-before-text")
            }
            if fitsCaretFirst {
                return commit(caret: caretFirst, reported: reported, window: window, text: text, length: length, previousOffset: offset, action: "caret-before-text")
            }
            return ("pending", apply(offset, to: reported, length: length))
        }
        if previous.recentMovesAddUp(to: lengthChange) {
            return commit(caret: caretFirst, reported: reported, window: window, text: text, length: length, previousOffset: offset, action: "ambiguous-caret-before-text")
        }
        state?.ambiguousText = text
        return ("ambiguous-text-before-caret", Correction(range: NSRange(location: textFirst, length: 0), offset: textFirst - reported.location))
    }

    private func commit(
        caret: Int?,
        reported: NSRange,
        window: WindowIdentity,
        text: String,
        length: Int,
        previousOffset: Int?,
        action: String = "learned"
    ) -> (String, Correction) {
        var learnedOffset = previousOffset
        var resolvedAction = "edit-unresolved"
        if let caret {
            let learned = caret - reported.location
            if abs(learned) <= Self.maximumOffset {
                learnedOffset = learned
                resolvedAction = action
            } else {
                resolvedAction = "edit-out-of-range"
            }
        }
        state = State(window: window, text: text, reported: reported, offset: learnedOffset)
        return (resolvedAction, apply(learnedOffset, to: reported, length: length))
    }

    private static func trace(_ action: String, reported: NSRange, baseline: NSRange?, length: Int, baselineLength: Int?, offset: Int?, result: Int) {
        SuggestionPipelineLog.log("docs-selection", fields: [
            "action=\(action)",
            "reported=\(reported.location):\(reported.length)",
            "baseline=\(baseline.map { "\($0.location):\($0.length)" } ?? "nil")",
            "len=\(length)",
            "baselineLen=\(baselineLength.map(String.init) ?? "nil")",
            "offset=\(offset.map(String.init) ?? "nil")",
            "result=\(result)"
        ])
    }

    private func apply(_ offset: Int?, to reported: NSRange, length: Int) -> Correction {
        guard let offset, offset != 0 else {
            return Correction(range: reported, offset: 0)
        }
        let location = reported.location + offset
        guard location >= 0, location + reported.length <= length else {
            return Correction(range: reported, offset: 0)
        }
        return Correction(range: NSRange(location: location, length: reported.length), offset: offset)
    }

    static func editRange(old: String, new: String) -> ClosedRange<Int>? {
        let oldUnits = Array(old.utf16)
        let newUnits = Array(new.utf16)
        guard oldUnits != newUnits else { return nil }
        let shared = min(oldUnits.count, newUnits.count)
        var prefix = 0
        while prefix < shared, oldUnits[prefix] == newUnits[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < shared,
              oldUnits[oldUnits.count - 1 - suffix] == newUnits[newUnits.count - 1 - suffix] {
            suffix += 1
        }
        let inserted = newUnits.count - oldUnits.count
        let lower = max(0, newUnits.count - suffix)
        let upper = min(newUnits.count, prefix + max(inserted, 0))
        return lower <= upper ? lower...upper : (newUnits.count - suffix)...(newUnits.count - suffix)
    }

    static func editedCaret(old: String, new: String, hint: Int, expected: Int? = nil) -> Int? {
        guard let range = editRange(old: old, new: new) else { return nil }
        let lower = range.lowerBound
        let upper = range.upperBound
        let inserted = (new as NSString).length - (old as NSString).length
        if let expected, (lower...upper).contains(expected) {
            return expected
        }
        if lower < upper, expected == nil {
            return nil
        }
        if inserted > 0 {
            return upper
        }
        return min(max(hint, lower), upper)
    }
}
