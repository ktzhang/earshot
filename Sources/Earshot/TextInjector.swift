import AppKit
import Carbon.HIToolbox

/// What one insertion put into which application: enough to find it again
/// and take it back out. `Specs/Cancelling.md`.
struct Insertion: Equatable {
    /// The text as it went in, after casing and spacing.
    var text: String
    var processIdentifier: pid_t?
}

protocol TextInjecting {
    /// On the main actor: it reads a setting, reads the focused field, and
    /// drives the pasteboard, all of which belong there. Both call sites are
    /// already there too.
    @MainActor @discardableResult func inject(text: String) -> Insertion

    /// Press Return in whatever is focused — a moment later when it follows a
    /// paste, so the application has taken the text before being asked to send
    /// it. What the spoken command does: `Specs/SubmitCommand.md`.
    @MainActor func pressReturn(afterPaste: Bool)

    /// Take `insertion` back out, if it is still what sits before the caret in
    /// the application it went into. Whether it did.
    @MainActor func remove(_ insertion: Insertion) -> Bool
}

/// Pastes text by putting it on the general pasteboard, simulating Cmd+V, then
/// restoring whatever was on the pasteboard before.
///
/// `performPaste`, `performReturn` and the delays exist so tests can exercise
/// the clipboard save/restore and the Return that follows a paste without
/// posting synthetic keys into whichever application happens to be focused.
struct PasteboardTextInjector: TextInjecting {
    var pasteboard: NSPasteboard = .general
    var performPaste: () -> Void = PasteboardTextInjector.simulatePaste
    var performReturn: () -> Void = PasteboardTextInjector.simulateReturn
    var performBackspaces: (Int) -> Void = PasteboardTextInjector.simulateBackspaces
    var restoreDelay: TimeInterval = 0.3

    /// How long Return waits behind a paste. The paste lands asynchronously, and
    /// a Return that overtook it would send what the field held before.
    var returnDelay: TimeInterval = 0.15

    /// Whether to separate the insertion from what is already in the field,
    /// whether to case its front to suit the sentence, and what is around the
    /// caret when either of them asks.
    ///
    /// All three are read at the moment of the insertion: the settings so that
    /// toggling one applies to the next utterance rather than to the next
    /// launch, the surroundings so that both rules follow the caret rather than
    /// what was inserted last. Closures so tests can place a caret without an
    /// application to read it out of.
    var spacesInsertedText: @MainActor () -> Bool = { AppSettings.shared.spaceInsertedText }
    var matchesSentenceCase: @MainActor () -> Bool = { AppSettings.shared.matchSentenceCase }
    var caretContext: @MainActor () -> CaretContext = { FocusedField.caretContext() }

    /// Which application is frontmost, and the text before the caret reaching
    /// back the given number of UTF-16 units: what a removal checks the
    /// insertion against.
    var frontmostProcess: @MainActor () -> pid_t? = { NSWorkspace.shared.frontmostApplication?.processIdentifier }
    var textBeforeCaret: @MainActor (Int) -> String = { FocusedField.caretContext(lookingBack: $0).before }

    @discardableResult
    func inject(text: String) -> Insertion {
        // Asked before anything is pasted or scheduled: it is the application
        // the paste lands in, and the first ask of the system is slow enough
        // to open a gap between two quick insertions' pending restores.
        let process = frontmostProcess()
        let spacing = spacesInsertedText()
        let casing = matchesSentenceCase()
        // One read for both rules. Asking the focused application twice would
        // cost twice as much for the same two answers, and a caret that moved
        // between the reads would have them disagree.
        let context = spacing || casing ? caretContext() : .unknown

        // Cased before it is spaced, since casing works off the front of the
        // transcription and spacing would put a space in front of it. Both
        // before the pasteboard rather than typed around the paste: what goes
        // in is one insertion, which is one undo.
        var text = text
        if casing { text = InsertionCasing.apply(to: text, in: context) }
        if spacing { text = InsertionSpacing.apply(to: text, in: context) }

        let previousContents = pasteboard.string(forType: .string)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        performPaste()

        if let previous = previousContents {
            DispatchQueue.main.asyncAfter(deadline: .now() + restoreDelay) {
                pasteboard.clearContents()
                pasteboard.setString(previous, forType: .string)
            }
        }
        return Insertion(text: text, processIdentifier: process)
    }

    /// Backspaces, as many as the insertion has characters, once the text
    /// before the caret shows it is still there and still the last thing in
    /// the field. Anything typed, moved or sent since makes it text that is
    /// no longer Earshot's to delete, so the check failing deletes nothing.
    func remove(_ insertion: Insertion) -> Bool {
        guard !insertion.text.isEmpty,
              insertion.processIdentifier == frontmostProcess(),
              textBeforeCaret(insertion.text.utf16.count + 1).hasSuffix(insertion.text) else {
            return false
        }
        performBackspaces(insertion.text.count)
        return true
    }

    func pressReturn(afterPaste: Bool) {
        guard afterPaste else {
            performReturn()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + returnDelay, execute: performReturn)
    }

    /// A plain Return, whatever is held: an inherited Shift would make it a new
    /// line in a chat app rather than a send.
    static func simulateReturn() {
        let source = CGEventSource(stateID: .hidSystemState)
        for isDown in [true, false] {
            let key = CGEvent(keyboardEventSource: source, virtualKey: UInt16(kVK_Return), keyDown: isDown)
            key?.flags = []
            key?.post(tap: .cghidEventTap)
        }
    }

    static func simulateBackspaces(_ count: Int) {
        let source = CGEventSource(stateID: .hidSystemState)
        for _ in 0..<count {
            for isDown in [true, false] {
                let key = CGEvent(keyboardEventSource: source, virtualKey: UInt16(kVK_Delete), keyDown: isDown)
                key?.flags = []
                key?.post(tap: .cghidEventTap)
            }
        }
    }

    static func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: UInt16(kVK_ANSI_V), keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: UInt16(kVK_ANSI_V), keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cghidEventTap)
    }
}
