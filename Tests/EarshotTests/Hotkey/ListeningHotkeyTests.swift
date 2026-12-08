import AppKit
import XCTest
@testable import Earshot

/// `Specs/Settings.md` and `Specs/StatusDisplay.md` — what a recorded
/// combination shows as, and what survives a restart.
final class ListeningHotkeyTests: XCTestCase {

    private let controlOptionD = ListeningHotkey(keyCode: 2,
                                                 character: "d",
                                                 modifiers: [.control, .option])

    // MARK: - What the row and the menu show

    func testShowsModifiersInTheOrderMacOSWritesThem() {
        let hotkey = ListeningHotkey(keyCode: 2,
                                     character: "d",
                                     modifiers: [.command, .shift, .option, .control])

        XCTAssertEqual(hotkey.displayString, "⌃⌥⇧⌘D")
    }

    func testShowsTheCombinationRecorded() {
        XCTAssertEqual(controlOptionD.displayString, "⌃⌥D")
    }

    /// A modifier held on its own is the combination hold-to-listen will want,
    /// and it types nothing — so there is a modifier to show and no key.
    func testShowsAModifierHeldOnItsOwn() {
        let rightOption = ListeningHotkey(keyCode: 61, character: "", modifiers: [.option])

        XCTAssertTrue(rightOption.isModifierOnly)
        XCTAssertEqual(rightOption.displayString, "⌥")
    }

    func testNamesKeysThatWouldDrawAsBlank() {
        let hotkey = ListeningHotkey(keyCode: 49, character: " ", modifiers: [.control])

        XCTAssertEqual(hotkey.displayString, "⌃␣")
    }

    /// `NSMenuItem` has no way to draw a modifier on its own, so the item
    /// shows no shortcut rather than a bare ⌥.
    func testAModifierOnItsOwnHasNoMenuKeyEquivalent() {
        let rightOption = ListeningHotkey(keyCode: 61, character: "", modifiers: [.option])

        XCTAssertEqual(rightOption.menuKeyEquivalent, "")
        XCTAssertEqual(controlOptionD.menuKeyEquivalent, "d")
    }

    // MARK: - Storage

    func testRoundTripsThroughStorage() {
        let restored = ListeningHotkey(stored: controlOptionD.stored)

        XCTAssertEqual(restored, controlOptionD)
    }

    func testAModifierOnItsOwnRoundTripsWithTheKeyThatDistinguishesIt() {
        // The flags cannot tell Right Option from Left; the key code is the
        // only thing that can, so it has to survive the trip.
        let rightOption = ListeningHotkey(keyCode: 61, character: "", modifiers: [.option])

        XCTAssertEqual(ListeningHotkey(stored: rightOption.stored), rightOption)
        XCTAssertNotEqual(ListeningHotkey(stored: rightOption.stored),
                          ListeningHotkey(keyCode: 58, character: "", modifiers: [.option]))
    }

    func testRefusesStoredValuesThatAreNotOurs() {
        XCTAssertNil(ListeningHotkey(stored: [:]))
        XCTAssertNil(ListeningHotkey(stored: ["keyCode": "two", "character": "d", "modifiers": 0]))
        XCTAssertNil(ListeningHotkey(stored: ["keyCode": 2, "character": "d"]))
    }

    /// Caps lock and the function bit ride along on presses that have nothing
    /// to do with them — the same combination has to compare equal either way.
    func testNormalizingDropsFlagsAShortcutIsNotWrittenWith() {
        let noisy: NSEvent.ModifierFlags = [.control, .option, .capsLock, .function, .numericPad]

        XCTAssertEqual(ListeningHotkey.normalized(noisy), [.control, .option])
    }

    // MARK: - fn

    private let fn = ListeningHotkey(keyCode: ListeningHotkey.functionKeyCode, character: "", modifiers: [.function])

    /// fn types nothing and has no symbol of its own in a shortcut.
    func testShowsFnAsFn() {
        XCTAssertTrue(fn.isModifierOnly)
        XCTAssertEqual(fn.displayString, "fn")
    }

    func testFnSurvivesStorage() {
        XCTAssertEqual(ListeningHotkey(stored: fn.stored), fn)
    }

    /// Only fn's own key keeps the function bit: an arrow key carries the
    /// same bit, and ⌃→ has to compare equal however it was pressed.
    func testTheFunctionBitCountsOnlyOnFnsOwnKey() {
        XCTAssertEqual(ListeningHotkey.modifiers(of: [.control, .function], forKey: 123), [.control])
        XCTAssertEqual(ListeningHotkey.modifiers(of: [.function], forKey: ListeningHotkey.functionKeyCode), [.function])
    }

    /// The menu names a modifier held on its own with its side, since a bare ⌥
    /// would not say which; fn is fn.
    func testTheMenuNamesAModifierHeldOnItsOwnWithItsSide() {
        XCTAssertEqual(ListeningHotkey(keyCode: 61, character: "", modifiers: [.option]).sidedLabel, "Right ⌥")
        XCTAssertEqual(ListeningHotkey(keyCode: 58, character: "", modifiers: [.option]).sidedLabel, "Left ⌥")
        XCTAssertEqual(ListeningHotkey(keyCode: 54, character: "", modifiers: [.command]).sidedLabel, "Right ⌘")
        XCTAssertEqual(fn.sidedLabel, "fn")
    }
}
