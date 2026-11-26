@testable import AutoCompApp
import XCTest

final class GoogleDocsSelectionCorrectorTests: XCTestCase {
    private let head = "Baço de dimensões usuais, contornos regulares.\nIMPRESSÃO:\n"
    private let tail = "\nA impressão diagnóstica segue abaixo."

    func testLearnsFixedOffsetFromTypingAndAppliesItToCaretMoves() {
        let corrector = GoogleDocsSelectionCorrector()
        let offset = 10
        var typed = ""
        var last: GoogleDocsSelectionCorrector.Correction?
        for character in "Achados tomográficos " {
            typed.append(character)
            let text = head + typed + tail
            let trueCaret = (head + typed).utf16.count
            last = corrector.correct(
                reported: NSRange(location: trueCaret - offset, length: 0),
                text: text,
                processID: 7,
                documentID: "doc"
            )
        }
        let trueCaret = (head + typed).utf16.count
        XCTAssertEqual(last?.range, NSRange(location: trueCaret, length: 0))
        XCTAssertEqual(last?.offset, offset)

        let moved = corrector.correct(
            reported: NSRange(location: trueCaret - offset - 3, length: 0),
            text: head + typed + tail,
            processID: 7,
            documentID: "doc"
        )
        XCTAssertEqual(moved.range.location, trueCaret - 3)
    }

    func testIgnoresReadWhereTextChangedButCaretDidNot() {
        let corrector = GoogleDocsSelectionCorrector()
        var typed = ""
        for character in "Achados " {
            typed.append(character)
            _ = corrector.correct(
                reported: NSRange(location: (head + typed).utf16.count - 10, length: 0),
                text: head + typed + tail,
                processID: 7,
                documentID: "doc"
            )
        }
        let staleCaret = (head + typed).utf16.count - 10
        typed.removeLast()
        let stale = corrector.correct(
            reported: NSRange(location: staleCaret, length: 0),
            text: head + typed + tail,
            processID: 7,
            documentID: "doc"
        )
        XCTAssertEqual(stale.range.location, (head + typed).utf16.count)
        let settled = corrector.correct(
            reported: NSRange(location: staleCaret - 1, length: 0),
            text: head + typed + tail,
            processID: 7,
            documentID: "doc"
        )
        XCTAssertEqual(settled.offset, 10)
    }

    func testPastedWordEndingInSpaceKeepsCaretAfterTheWord() {
        let corrector = GoogleDocsSelectionCorrector()
        var typed = ""
        for character in "Achados compatíveis " {
            typed.append(character)
            _ = corrector.correct(
                reported: NSRange(location: (head + typed).utf16.count - 10, length: 0),
                text: head + typed + tail,
                processID: 7,
                documentID: "doc"
            )
        }
        let reportedBefore = (head + typed).utf16.count - 10
        typed += "de "
        let afterPaste = corrector.correct(
            reported: NSRange(location: reportedBefore + 2, length: 0),
            text: head + typed + tail,
            processID: 7,
            documentID: "doc"
        )
        XCTAssertEqual(afterPaste.range.location, (head + typed).utf16.count)
    }

    func testPasteSettlesAfterTextFirstOrCaretFirstUpdates() {
        for textFirst in [true, false] {
            let corrector = GoogleDocsSelectionCorrector()
            var typed = ""
            for character in "Achados compatíveis " {
                typed.append(character)
                _ = corrector.correct(
                    reported: NSRange(location: (head + typed).utf16.count - 10, length: 0),
                    text: head + typed + tail,
                    processID: 7,
                    documentID: "doc"
                )
            }
            let oldText = head + typed + tail
            let reportedBefore = (head + typed).utf16.count - 10
            typed += "com "
            let newText = head + typed + tail
            let reportedAfter = reportedBefore + 3
            if textFirst {
                let intermediate = corrector.correct(reported: NSRange(location: reportedBefore, length: 0), text: newText, processID: 7, documentID: "doc")
                XCTAssertEqual(intermediate.range.location, (head + typed).utf16.count)
            } else {
                _ = corrector.correct(reported: NSRange(location: reportedAfter, length: 0), text: oldText, processID: 7, documentID: "doc")
            }
            let settled = corrector.correct(reported: NSRange(location: reportedAfter, length: 0), text: newText, processID: 7, documentID: "doc")
            XCTAssertEqual(settled.range.location, (head + typed).utf16.count, "textFirst=\(textFirst)")
            let again = corrector.correct(reported: NSRange(location: reportedAfter, length: 0), text: newText, processID: 7, documentID: "doc")
            XCTAssertEqual(again.range.location, (head + typed).utf16.count, "textFirst=\(textFirst)")
        }
    }

    func testAppendingAfterNormalizedParagraphFinalSpaceLandsAfterTheWord() {
        let corrector = GoogleDocsSelectionCorrector()
        let before = head + "Achados " + tail
        let caretBefore = (head + "Achados ").utf16.count
        _ = corrector.correct(reported: NSRange(location: caretBefore - 10, length: 0), text: before, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: caretBefore - 9, length: 0), text: head + "Achados t" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: caretBefore - 10, length: 0), text: before, processID: 7, documentID: "doc")
        let after = head + "Achados de " + tail
        let settled = corrector.correct(reported: NSRange(location: caretBefore - 7, length: 0), text: after, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, (head + "Achados de ").utf16.count)
    }

    func testEnterInRunOfEmptyLinesKeepsCaretOnTheNewLine() {
        let corrector = GoogleDocsSelectionCorrector()
        let prefix = head
        let rest = tail
        var typed = ""
        for character in "Ab" {
            typed.append(character)
            _ = corrector.correct(reported: NSRange(location: (prefix + typed).utf16.count - 10, length: 0), text: prefix + typed + rest, processID: 7, documentID: "doc")
        }
        typed = "A"
        _ = corrector.correct(reported: NSRange(location: (prefix + typed).utf16.count - 10, length: 0), text: prefix + typed + rest, processID: 7, documentID: "doc")
        typed = ""
        let emptyLineCaret = prefix.utf16.count
        let onEmpty = corrector.correct(reported: NSRange(location: emptyLineCaret - 10, length: 0), text: prefix + rest, processID: 7, documentID: "doc")
        XCTAssertEqual(onEmpty.range.location, emptyLineCaret)
        let afterEnter = corrector.correct(reported: NSRange(location: emptyLineCaret - 10, length: 0), text: prefix + "\n" + rest, processID: 7, documentID: "doc")
        XCTAssertEqual(afterEnter.range.location, emptyLineCaret + 1)
        let text = prefix + "\n" + rest
        let after = (text as NSString).substring(from: afterEnter.range.location)
        XCTAssertTrue(after.hasPrefix("\n"), "caret must be on an empty line")
    }

    func testAmbiguousFirstEditInsideRepeatedRunDoesNotLearnFalseOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let before = head + "aboo" + tail
        let caret = (head + "abo").utf16.count
        _ = corrector.correct(reported: NSRange(location: caret, length: 0), text: before, processID: 7, documentID: "doc")
        let after = corrector.correct(reported: NSRange(location: caret + 1, length: 0), text: head + "abooo" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(after.range.location, caret + 1)
        XCTAssertEqual(after.offset, 0)
        let moved = corrector.correct(reported: NSRange(location: caret - 1, length: 0), text: head + "abooo" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, caret - 1)
    }

    func testCaretMoveBeforeAmbiguousInsertionDoesNotLearnFalseOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        _ = corrector.correct(reported: NSRange(location: start, length: 0), text: head + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 1, length: 0), text: head + "a" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "ab" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: head + "abo" + tail, processID: 7, documentID: "doc")
        let calibrated = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: head + "aboo" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(calibrated.offset, 0)

        let moved = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: head + "aboo" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, start + 3)

        let inserted = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: head + "abooo" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(inserted.range.location, start + 4)
        XCTAssertEqual(inserted.offset, 0)
    }

    func testUnknownDocumentNeitherLearnsNorReusesAnOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        var typed = ""
        var last: GoogleDocsSelectionCorrector.Correction?
        for character in "Achados " {
            typed.append(character)
            last = corrector.correct(
                reported: NSRange(location: (head + typed).utf16.count - 10, length: 0),
                text: head + typed + tail,
                processID: 7,
                documentID: nil
            )
        }
        XCTAssertEqual(last?.offset, 0)
        XCTAssertEqual(last?.range.location, (head + typed).utf16.count - 10)

        for character in "x" {
            _ = corrector.correct(reported: NSRange(location: (head + typed).utf16.count - 10, length: 0), text: head + typed + tail, processID: 7, documentID: "doc-a")
            typed.append(character)
            _ = corrector.correct(reported: NSRange(location: (head + typed).utf16.count - 10, length: 0), text: head + typed + tail, processID: 7, documentID: "doc-a")
        }
        let unknown = corrector.correct(reported: NSRange(location: 40, length: 0), text: head + typed + tail, processID: 7, documentID: nil)
        XCTAssertEqual(unknown.range.location, 40)
        XCTAssertEqual(unknown.offset, 0)
    }

    func testMovedCaretThenEditSettlesInEitherPublicationOrder() {
        enum Order { case caretFirst, textFirst, together }
        for order in [Order.caretFirst, .textFirst, .together] {
            let corrector = GoogleDocsSelectionCorrector()
            let start = head.utf16.count
            var reads = [(start, head + tail)]
            for (index, text) in ["a", "ab", "abo", "aboo"].enumerated() {
                reads.append((start + index + 1, head + text + tail))
            }
            for (caret, text) in reads {
                _ = corrector.correct(reported: NSRange(location: caret, length: 0), text: text, processID: 7, documentID: "doc")
            }
            let old = head + "aboo" + tail
            let new = head + "abooo" + tail
            _ = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: old, processID: 7, documentID: "doc")

            switch order {
            case .caretFirst:
                _ = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: old, processID: 7, documentID: "doc")
            case .textFirst:
                let textOnly = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: new, processID: 7, documentID: "doc")
                XCTAssertEqual(textOnly.range.location, start + 4, "text-first intermediate read")
            case .together:
                break
            }
            let settled = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: new, processID: 7, documentID: "doc")
            XCTAssertEqual(settled.range.location, start + 4, "\(order)")
            XCTAssertEqual(settled.offset, 0, "\(order)")
            let again = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: new, processID: 7, documentID: "doc")
            XCTAssertEqual(again.range.location, start + 4, "\(order)")
            let movedAfter = corrector.correct(reported: NSRange(location: start + 5, length: 0), text: new, processID: 7, documentID: "doc")
            XCTAssertEqual(movedAfter.range.location, start + 5, "\(order)")
            XCTAssertEqual(movedAfter.offset, 0, "\(order)")
        }
    }

    func testUserCaretMovesBeforeTextFirstEditLearnNoFalseOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        var reads = [(start, head + tail)]
        for (index, text) in ["a", "ab", "abo", "aboo"].enumerated() {
            reads.append((start + index + 1, head + text + tail))
        }
        for (caret, text) in reads {
            _ = corrector.correct(reported: NSRange(location: caret, length: 0), text: text, processID: 7, documentID: "doc")
        }
        let old = head + "aboo" + tail
        let new = head + "abooo" + tail
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: old, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: old, processID: 7, documentID: "doc")

        let textOnly = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(textOnly.offset, 0, "no offset may be learned from the ambiguous read")

        let settled = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, start + 4)
        XCTAssertEqual(settled.offset, 0)
        let movedAfter = corrector.correct(reported: NSRange(location: start + 5, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(movedAfter.range.location, start + 5)
        XCTAssertEqual(movedAfter.offset, 0)
    }

    func testUncalibratedCaretFirstEditThenCaretMoveLearnsNoFalseOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "ab" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: head + "ab" + tail, processID: 7, documentID: "doc")
        let settled = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: head + "abc" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, start + 3)
        let moved = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "abc" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, start + 2)
        XCTAssertEqual(moved.offset, 0)
    }

    func testUncalibratedTextFirstEditAfterCaretMoveLearnsNoOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        _ = corrector.correct(reported: NSRange(location: start + 1, length: 0), text: head + "abcd" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "abcd" + tail, processID: 7, documentID: "doc")
        let textOnly = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "abXcd" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(textOnly.range.location, start + 3)
        let settled = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: head + "abXcd" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, start + 3)
        XCTAssertEqual(settled.offset, 0)
    }

    func testUncalibratedTextFirstEditWithoutCaretMoveCalibratesShiftedCaret() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        _ = corrector.correct(reported: NSRange(location: start + 1, length: 0), text: head + "abcd" + tail, processID: 7, documentID: "doc")
        let textOnly = corrector.correct(reported: NSRange(location: start + 1, length: 0), text: head + "abXcd" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(textOnly.range.location, start + 3)
        let settled = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: head + "abXcd" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, start + 3)
        XCTAssertEqual(settled.offset, 1)
        let moved = corrector.correct(reported: NSRange(location: start, length: 0), text: head + "abXcd" + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, start + 1)
    }

    func testCaretPublishedInTwoStepsBeforeAmbiguousTextLearnsNoOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        let start = head.utf16.count
        var reads = [(start, head + tail)]
        for (index, text) in ["a", "ab", "abo", "aboo"].enumerated() {
            reads.append((start + index + 1, head + text + tail))
        }
        for (caret, text) in reads {
            _ = corrector.correct(reported: NSRange(location: caret, length: 0), text: text, processID: 7, documentID: "doc")
        }
        let old = head + "aboo" + tail
        let new = head + "aboooo" + tail
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: old, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: old, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: old, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: old, processID: 7, documentID: "doc")

        let settled = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(settled.range.location, start + 4)
        XCTAssertEqual(settled.offset, 0)
        let again = corrector.correct(reported: NSRange(location: start + 4, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(again.range.location, start + 4)
        let moved = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, start + 3)
        XCTAssertEqual(moved.offset, 0)
    }

    func testUserMovesInEmptyLinesDoNotSettleEnterWithoutCaret() {
        let corrector = GoogleDocsSelectionCorrector()
        let prefix = head + "q"
        let start = prefix.utf16.count
        _ = corrector.correct(reported: NSRange(location: start, length: 0), text: prefix + "\n\n\n\nZ" + tail, processID: 7, documentID: "doc")
        let old = prefix + "x\n\n\n\nZ" + tail
        let calibrated = corrector.correct(reported: NSRange(location: start + 1, length: 0), text: old, processID: 7, documentID: "doc")
        XCTAssertEqual(calibrated.offset, 0)
        for caret in [start + 2, start + 4, start + 3] {
            _ = corrector.correct(reported: NSRange(location: caret, length: 0), text: old, processID: 7, documentID: "doc")
        }
        let new = prefix + "x\n\n\n\n\nZ" + tail
        let enter = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(enter.range.location, start + 4)
        let again = corrector.correct(reported: NSRange(location: start + 3, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(again.range.location, start + 4)

        let moved = corrector.correct(reported: NSRange(location: start + 5, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(moved.range.location, start + 5)
        XCTAssertEqual(moved.offset, 0)
        let movedAgain = corrector.correct(reported: NSRange(location: start + 2, length: 0), text: new, processID: 7, documentID: "doc")
        XCTAssertEqual(movedAgain.range.location, start + 2)
    }

    func testCollapsedSelectionReplacementDoesNotBlockLaterEditInference() {
        let corrector = GoogleDocsSelectionCorrector()
        let offset = 10
        var typed = ""
        for character in "Achados " {
            typed.append(character)
            _ = corrector.correct(reported: NSRange(location: (head + typed).utf16.count - offset, length: 0), text: head + typed + tail, processID: 7, documentID: "doc")
        }
        let selection = NSRange(location: head.utf16.count - offset, length: 7)
        _ = corrector.correct(reported: selection, text: head + typed + tail, processID: 7, documentID: "doc")
        typed = "X "
        let pending = corrector.correct(reported: selection, text: head + typed + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(pending.offset, offset)
        let collapsed = corrector.correct(reported: NSRange(location: head.utf16.count + 1 - offset, length: 0), text: head + typed + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(collapsed.range.location, head.utf16.count + 1)

        let caret = (head + "Xa").utf16.count
        let learned = corrector.correct(reported: NSRange(location: caret - 3, length: 0), text: head + "Xa " + tail, processID: 7, documentID: "doc")
        XCTAssertEqual(learned.range.location, caret)
        XCTAssertEqual(learned.offset, 3)
    }

    func testOffsetLearnedInOneDocumentDoesNotApplyToAnother() {
        let corrector = GoogleDocsSelectionCorrector()
        var typed = ""
        for character in "Achados " {
            typed.append(character)
            _ = corrector.correct(
                reported: NSRange(location: (head + typed).utf16.count - 10, length: 0),
                text: head + typed + tail,
                processID: 7,
                documentID: "doc-a"
            )
        }
        let otherCaret = (head + "Ach").utf16.count
        let other = corrector.correct(
            reported: NSRange(location: otherCaret, length: 0),
            text: head + typed + tail,
            processID: 7,
            documentID: "doc-b"
        )
        XCTAssertEqual(other.range.location, otherCaret)
    }

    func testCorrectReportsStayUnchanged() {
        let corrector = GoogleDocsSelectionCorrector()
        var typed = ""
        var last: GoogleDocsSelectionCorrector.Correction?
        for character in "O paciente apresenta " {
            typed.append(character)
            last = corrector.correct(
                reported: NSRange(location: (head + typed).utf16.count, length: 0),
                text: head + typed + tail,
                processID: 7,
                documentID: "doc"
            )
        }
        XCTAssertEqual(last?.offset, 0)
        XCTAssertEqual(last?.range.location, (head + typed).utf16.count)
    }

    func testRepeatedCharacterUsesHintToResolveAmbiguity() {
        XCTAssertNil(GoogleDocsSelectionCorrector.editedCaret(old: "aboo", new: "abooo", hint: 3))
        XCTAssertEqual(GoogleDocsSelectionCorrector.editedCaret(old: "aboo", new: "abooo", hint: 3, expected: 4), 4)
        XCTAssertEqual(GoogleDocsSelectionCorrector.editedCaret(old: "com \nA", new: "com de \nA", hint: 6, expected: 7), 7)
        XCTAssertNil(GoogleDocsSelectionCorrector.editedCaret(old: "a  b", new: "a b", hint: 1))
        XCTAssertEqual(GoogleDocsSelectionCorrector.editedCaret(old: "ab c", new: "abx c", hint: 0), 3)
        XCTAssertEqual(GoogleDocsSelectionCorrector.editedCaret(old: "abx c", new: "ab c", hint: 9), 2)
    }

    func testDifferentWindowDoesNotReuseOffset() {
        let corrector = GoogleDocsSelectionCorrector()
        _ = corrector.correct(reported: NSRange(location: 5, length: 0), text: head + "A" + tail, processID: 7, documentID: "doc")
        _ = corrector.correct(reported: NSRange(location: 5, length: 0), text: head + "Ab" + tail, processID: 7, documentID: "doc")
        let other = corrector.correct(reported: NSRange(location: 4, length: 0), text: "Data: 22/07/2026\nOutro trecho", processID: 7, documentID: "doc")
        XCTAssertEqual(other.offset, 0)
        XCTAssertEqual(other.range.location, 4)
    }
}
