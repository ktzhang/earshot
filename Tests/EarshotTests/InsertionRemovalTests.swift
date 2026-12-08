import AppKit
import XCTest
@testable import Earshot

/// `Specs/Cancelling.md` — "scratch that" on its own takes the last paste back
/// out, but only while it is still what sits before the caret in the
/// application it went into.
@MainActor
final class InsertionRemovalTests: EarshotTestCase {
    // XCTest's setUp/tearDown are nonisolated; XCTest runs them serially on
    // the same thread as the test body, so this is safe.
    nonisolated(unsafe) private var pasteboard: NSPasteboard!

    override func setUpWithError() throws {
        try super.setUpWithError()
        pasteboard = NSPasteboard(name: NSPasteboard.Name("earshot.tests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        pasteboard.releaseGlobally()
        pasteboard = nil
        try super.tearDownWithError()
    }

    /// An injector whose field holds `before` up to the caret and whose
    /// frontmost application is `process`, recording the Backspaces it would
    /// have pressed rather than pressing them.
    private func makeInjector(before: String,
                              process: pid_t? = 42,
                              backspaces: TestBox<[Int]>,
                              lookedBack: TestBox<[Int]> = TestBox([])) -> PasteboardTextInjector {
        var injector = PasteboardTextInjector()
        injector.pasteboard = pasteboard
        injector.performPaste = {}
        injector.spacesInsertedText = { false }
        injector.matchesSentenceCase = { false }
        injector.caretContext = { .unknown }
        injector.frontmostProcess = { process }
        injector.textBeforeCaret = { length in
            lookedBack.mutate { $0.append(length) }
            return before
        }
        injector.performBackspaces = { count in backspaces.mutate { $0.append(count) } }
        return injector
    }

    func testAPasteReportsWhatWentInAndWhere() {
        let injector = makeInjector(before: "", backspaces: TestBox([]))
        XCTAssertEqual(injector.inject(text: "Hello."), Insertion(text: "Hello.", processIdentifier: 42))
    }

    func testAnInsertionStillBeforeTheCaretIsTakenBackOut() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "Dear team, Meet at 3.", backspaces: backspaces)

        XCTAssertTrue(injector.remove(Insertion(text: " Meet at 3.", processIdentifier: 42)))
        XCTAssertEqual(backspaces.value, [11])
    }

    /// The field is read back far enough to see the whole insertion, not just
    /// the stretch the casing rules need.
    func testTheFieldIsReadBackFarEnoughForTheWholeInsertion() {
        let lookedBack = TestBox<[Int]>([])
        let long = String(repeating: "a", count: 200)
        let injector = makeInjector(before: long, backspaces: TestBox([]), lookedBack: lookedBack)

        XCTAssertTrue(injector.remove(Insertion(text: long, processIdentifier: 42)))
        XCTAssertEqual(lookedBack.value, [201])
    }

    /// Backspace removes characters, which is what is counted — not the
    /// UTF-16 units the field is read in.
    func testBackspacesCountCharacters() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "Ça va? 👍🏽", backspaces: backspaces)

        XCTAssertTrue(injector.remove(Insertion(text: "Ça va? 👍🏽", processIdentifier: 42)))
        XCTAssertEqual(backspaces.value, [8])
    }

    func testTextTypedSinceLeavesItAlone() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "Meet at 3. And more", backspaces: backspaces)

        XCTAssertFalse(injector.remove(Insertion(text: "Meet at 3.", processIdentifier: 42)))
        XCTAssertTrue(backspaces.value.isEmpty)
    }

    func testAnotherApplicationLeavesItAlone() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "Meet at 3.", process: 7, backspaces: backspaces)

        XCTAssertFalse(injector.remove(Insertion(text: "Meet at 3.", processIdentifier: 42)))
        XCTAssertTrue(backspaces.value.isEmpty)
    }

    /// Sent by Return, or the caret moved somewhere else: nothing of it is
    /// before the caret any more.
    func testAFieldThatNoLongerHoldsItLeavesItAlone() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "", backspaces: backspaces)

        XCTAssertFalse(injector.remove(Insertion(text: "Meet at 3.", processIdentifier: 42)))
        XCTAssertTrue(backspaces.value.isEmpty)
    }

    func testNothingInsertedIsNothingRemoved() {
        let backspaces = TestBox<[Int]>([])
        let injector = makeInjector(before: "Anything", backspaces: backspaces)

        XCTAssertFalse(injector.remove(Insertion(text: "", processIdentifier: 42)))
        XCTAssertTrue(backspaces.value.isEmpty)
    }
}
