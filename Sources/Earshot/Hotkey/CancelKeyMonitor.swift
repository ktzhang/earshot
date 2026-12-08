import AppKit
import Carbon.HIToolbox

/// Esc, wherever the user is typing, to throw away the utterance Earshot is
/// hearing or transcribing. `Specs/Cancelling.md`.
///
/// A session event tap, like the listening hotkey's, because it can swallow
/// what it acts on: while there is an utterance to throw away the user meant
/// Earshot, and the app underneath must not act on the same Esc. Any other
/// time Esc passes through untouched, as does Esc with a modifier held.
///
/// Needs Accessibility, which Earshot already has for pasting. `start()` builds
/// the tap once the grant exists and does nothing before that.
@MainActor
final class CancelKeyMonitor {
    static let shared = CancelKeyMonitor()

    /// Whether there is an utterance to throw away right now.
    var isUtteranceInFlight: () -> Bool = { false }

    /// Esc went down while there was.
    var onCancel: (() -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    /// Build the tap if there is none yet. Safe to call repeatedly: the launch
    /// that grants Accessibility has nothing to build one with until then.
    func start() {
        guard tap == nil else { return }

        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                          place: .headInsertEventTap,
                                          options: .defaultTap,
                                          eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue),
                                          callback: cancelKeyTapCallback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.tap = tap
        runLoopSource = source
    }

    /// What the tap does with one event: nil swallows it, anything else lets it
    /// through. Internal so the rule can be tested with synthesised events.
    func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)

        // macOS switches a tap off when it takes too long over an event, and
        // nothing else would switch it back on.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }

        guard type == .keyDown else { return pass }
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let modifiers = NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))
            .intersection([.command, .option, .control, .shift])
        guard keyCode == Int64(kVK_Escape), modifiers.isEmpty, isUtteranceInFlight() else { return pass }

        onCancel?()
        return nil
    }
}

/// Runs on the main run loop, which is where the tap's source was added.
private let cancelKeyTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let monitor = Unmanaged<CancelKeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    return MainActor.assumeIsolated { monitor.handle(type: type, event: event) }
}
