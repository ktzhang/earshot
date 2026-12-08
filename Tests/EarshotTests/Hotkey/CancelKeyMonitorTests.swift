import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Earshot

/// `Specs/Cancelling.md` — what Esc does, decided without a tap: swallowed and
/// acted on while an utterance is in flight, passed through otherwise.
///
/// Driven with synthesised events like `ListeningHotkeyMonitorTests`: building
/// the tap needs Accessibility and a real keystroke, but deciding what a press
/// means does not. Each event is held in a local for the length of the call, and
/// what the monitor returns is reduced to a `Bool` at once — the `Unmanaged`
/// it hands back does not own the event.
@MainActor
final class CancelKeyMonitorTests: XCTestCase {
    private var monitor: CancelKeyMonitor!
    private var inFlight = false
    private var cancels = 0

    override func setUp() {
        super.setUp()
        inFlight = false
        cancels = 0
        monitor = CancelKeyMonitor()
        monitor.isUtteranceInFlight = { [weak self] in self?.inFlight ?? false }
        monitor.onCancel = { [weak self] in self?.cancels += 1 }
    }

    override func tearDown() {
        monitor = nil
        super.tearDown()
    }

    private func key(_ keyCode: Int, flags: CGEventFlags = []) -> CGEvent {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true)!
        event.flags = flags
        return event
    }

    /// - Returns: whether the event reached the app underneath.
    private func send(_ event: CGEvent, as type: CGEventType = .keyDown) -> Bool {
        monitor.handle(type: type, event: event) != nil
    }

    func testEscDuringAnUtteranceIsSwallowedAndCancels() {
        inFlight = true
        let event = key(kVK_Escape)

        XCTAssertFalse(send(event), "the app underneath must not act on the same Esc")
        XCTAssertEqual(cancels, 1)
    }

    func testEscWithNothingInFlightReachesTheApp() {
        let event = key(kVK_Escape)

        XCTAssertTrue(send(event))
        XCTAssertEqual(cancels, 0)
    }

    func testEscWithAModifierReachesTheApp() {
        inFlight = true
        let event = key(kVK_Escape, flags: .maskCommand)

        XCTAssertTrue(send(event))
        XCTAssertEqual(cancels, 0)
    }

    /// Caps Lock is a state, not a modifier anyone is holding.
    func testCapsLockDoesNotCountAsAModifier() {
        inFlight = true
        let event = key(kVK_Escape, flags: .maskAlphaShift)

        XCTAssertFalse(send(event))
        XCTAssertEqual(cancels, 1)
    }

    func testOtherKeysReachTheApp() {
        inFlight = true
        let event = key(kVK_ANSI_A)

        XCTAssertTrue(send(event))
        XCTAssertEqual(cancels, 0)
    }

    func testOnlyAKeyGoingDownActs() {
        inFlight = true
        let event = key(kVK_Escape)

        XCTAssertTrue(send(event, as: .keyUp))
        XCTAssertEqual(cancels, 0)
    }
}
