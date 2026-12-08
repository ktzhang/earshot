import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Earshot

/// `Specs/Cancelling.md` — what Esc does, decided without a tap: swallowed and
/// acted on while an utterance is in flight, passed through otherwise.
@MainActor
final class CancelKeyMonitorTests: XCTestCase {
    private func key(_ code: Int, flags: CGEventFlags = []) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true))
        event.flags = flags
        return event
    }

    private func monitor(inFlight: Bool, cancels: TestBox<Int>) -> CancelKeyMonitor {
        let monitor = CancelKeyMonitor()
        monitor.isUtteranceInFlight = { inFlight }
        monitor.onCancel = { cancels.mutate { $0 += 1 } }
        return monitor
    }

    func testEscDuringAnUtteranceIsSwallowedAndCancels() throws {
        let cancels = TestBox(0)
        let result = monitor(inFlight: true, cancels: cancels).handle(type: .keyDown, event: try key(kVK_Escape))

        XCTAssertNil(result, "the app underneath must not act on the same Esc")
        XCTAssertEqual(cancels.value, 1)
    }

    func testEscWithNothingInFlightReachesTheApp() throws {
        let cancels = TestBox(0)
        let result = monitor(inFlight: false, cancels: cancels).handle(type: .keyDown, event: try key(kVK_Escape))

        XCTAssertNotNil(result)
        XCTAssertEqual(cancels.value, 0)
    }

    func testEscWithAModifierReachesTheApp() throws {
        let cancels = TestBox(0)
        let event = try key(kVK_Escape, flags: .maskCommand)
        let result = monitor(inFlight: true, cancels: cancels).handle(type: .keyDown, event: event)

        XCTAssertNotNil(result)
        XCTAssertEqual(cancels.value, 0)
    }

    /// Caps Lock is a state, not a modifier anyone is holding.
    func testCapsLockDoesNotCountAsAModifier() throws {
        let cancels = TestBox(0)
        let event = try key(kVK_Escape, flags: .maskAlphaShift)
        let result = monitor(inFlight: true, cancels: cancels).handle(type: .keyDown, event: event)

        XCTAssertNil(result)
        XCTAssertEqual(cancels.value, 1)
    }

    func testOtherKeysReachTheApp() throws {
        let cancels = TestBox(0)
        let result = monitor(inFlight: true, cancels: cancels).handle(type: .keyDown, event: try key(kVK_ANSI_A))

        XCTAssertNotNil(result)
        XCTAssertEqual(cancels.value, 0)
    }

    func testOnlyAKeyGoingDownActs() throws {
        let cancels = TestBox(0)
        let result = monitor(inFlight: true, cancels: cancels).handle(type: .keyUp, event: try key(kVK_Escape))

        XCTAssertNotNil(result)
        XCTAssertEqual(cancels.value, 0)
    }
}
