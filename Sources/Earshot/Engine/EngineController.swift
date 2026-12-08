import Combine
import Foundation

/// Owns the engine and translates its events into app state.
///
/// The seam between the engine and the UI: everything above it deals in
/// `AppState` and a start/activate/deactivate/stop surface, and never touches an
/// audio buffer or a model.
@MainActor
final class EngineController {
    private let appState: AppState
    private let injector: TextInjecting

    /// How to build the engine's microphone. A closure rather than a single
    /// instance because each restart gets a fresh engine, and a capture that
    /// has already been stopped cannot be reused.
    private let makeAudioSource: @Sendable () -> any AudioSource

    /// How to build a transcriber for a model. A closure because activating
    /// another model means loading different weights, which is a new
    /// transcriber rather than a swap inside the existing one.
    private let makeTranscriber: @Sendable (TranscriptionModel) -> any Transcribing

    /// Kept across restarts. Changing a language rebuilds the engine, and
    /// reloading the model each time would turn a settings toggle into a
    /// multi-second stall for no reason — the model does not depend on it.
    /// Changing the model is the one thing that does replace it.
    private var transcriber: (any Transcribing)?
    private var loadedModelID: String?

    private let settings: AppSettings

    private var engine: DictationEngine?

    /// The last paste, for "scratch that" to take back out. Forgotten once it
    /// is taken back, once something else is pasted, and once Return sends it.
    private var lastInsertion: Insertion?
    private var listener: Task<Void, Never>?
    private var translationObservation: AnyCancellable?
    private var pauseObservation: AnyCancellable?

    init(appState: AppState,
         injector: TextInjecting = PasteboardTextInjector(),
         makeTranscriber: @escaping @Sendable (TranscriptionModel) -> any Transcribing = { TranscriberFactory.make(for: $0) },
         makeAudioSource: @escaping @Sendable () -> any AudioSource = { AudioCapture() },
         settings: AppSettings? = nil) {
        self.appState = appState
        self.injector = injector
        self.makeTranscriber = makeTranscriber
        self.makeAudioSource = makeAudioSource
        // Resolved here rather than as a default argument: `AppSettings.shared`
        // is main actor isolated and a default argument is not.
        self.settings = settings ?? .shared
    }

    func start() {
        // An engine that failed to load is still an engine, and this guard
        // would turn every later attempt into a no-op — including the one
        // `AppDelegate` makes once the model it was missing has arrived. So a
        // failed engine is replaced rather than kept.
        //
        // Torn down rather than reused: the engine gives up at the first load
        // failure and never retries on its own. Immediately, with none of the
        // pause a restart takes, because it returns before starting the pump —
        // a load that failed never reached the microphone, so there is nothing
        // to wind down before the next one opens it.
        if engine != nil, appState.status == .error {
            stop()
        }

        guard engine == nil else { return }

        appState.status = .loading
        appState.errorMessage = nil

        let engine = DictationEngine(
            capture: makeAudioSource(),
            transcriber: transcriberForActiveModel()
        )
        self.engine = engine

        // Sorted, not just converted: `selectedLanguageCodes` is a Set, whose
        // iteration order changes between launches, and the engine's
        // single-language shortcut and detection fallback both depend on the
        // order it is given.
        let languages = settings.effectiveLanguageCodes.sorted()

        // Pushed in rather than passed to start(...): it applies to the next
        // batch, where a language change rebuilds the engine.
        let translates = settings.translateUnsupported
        translationObservation = settings.$translateUnsupported
            .sink { value in
                Task { await engine.setTranslatesUnsupported(value) }
            }
        // The same for the pause that ends a batch.
        let pause = settings.pauseBeforeInserting
        pauseObservation = settings.$pauseBeforeInserting
            .sink { value in
                Task { await engine.setSilenceDuration(value) }
            }

        listener = Task { [weak self] in
            let events = await engine.events()
            await engine.setTranslatesUnsupported(translates)
            await engine.setSilenceDuration(pause)
            await engine.start(languages: languages)
            for await event in events {
                guard let self else { return }
                self.handle(event)
            }
        }
    }

    /// The transcriber for whichever model is active, built anew when that is
    /// not the model already loaded.
    private func transcriberForActiveModel() -> any Transcribing {
        let model = settings.activeModel
        if let transcriber, loadedModelID == model.id {
            return transcriber
        }
        let fresh = makeTranscriber(model)
        transcriber = fresh
        loadedModelID = model.id
        return fresh
    }

    func activate() {
        Task { await engine?.activate() }
    }

    func deactivate() {
        Task { await engine?.deactivate() }
    }

    /// End the batch being recorded and stop, keeping what was said — what a
    /// hold-to-talk release means, as against `deactivate()`, which discards.
    func finish() {
        Task { await engine?.finish() }
    }

    /// Throw away the utterance being heard or transcribed — what Esc does.
    func cancelUtterance() {
        Task { await engine?.cancelUtterance() }
    }

    func stop() {
        appState.status = .stopped
        appState.errorMessage = nil

        listener?.cancel()
        listener = nil
        translationObservation = nil
        pauseObservation = nil

        let engine = self.engine
        self.engine = nil
        Task { await engine?.stop() }
    }

    private func handle(_ event: EngineEvent) {
        switch event {
        case .status:
            appState.status = .loading

        case .idle:
            appState.status = .idle

        case .ready:
            appState.status = .ready

        case .speechStart:
            appState.status = .listening

        case .transcribing:
            appState.status = .transcribing

        case .transcription(let text):
            deliver(text)

        case .cancelled:
            showCancelled()

        case .failed(let message):
            appState.status = .error
            appState.errorMessage = message

        // Deliberately touches neither the status nor the message. The engine
        // is still dictating, so the menu bar has nothing to say — and a
        // message left behind would outlive the utterance it describes.
        case .batchFailed:
            appState.triggerFailedBatch()

        case .languageDetected, .warning:
            break
        }
    }

    /// What happens to one transcription on its way to the focused field.
    private func deliver(_ text: String) {
        // Whisper describes non-speech rather than transcribing it, and in a
        // dictation app that description would be pasted into the user's
        // document. Filtered here rather than in the engine so the setting
        // takes effect immediately instead of on the next engine restart.
        let filter = AnnotationFilter(stripsParentheses: settings.stripAnnotations)
        let filtered = filter.filter(text)

        // Spoken punctuation before the dictionary, so a snippet that happens to
        // hold the word "period" is never altered; and before the commands, so
        // "…this PR period send" leaves a full stop for the command to follow,
        // and the commas that set "scratch that" apart are there to read.
        let punctuated = settings.spokenPunctuationEnabled ? SpokenPunctuation.apply(to: filtered) : filtered

        // The user's dictionary next, before the commands are looked for, so a
        // replacement can end in one: "my email address, send".
        let spoken = PersonalDictionary(entries: settings.dictionaryEntries).apply(to: punctuated)

        // "Scratch that" next: it decides what is left of the utterance, and
        // the Return command reads what is left. `Specs/Cancelling.md`.
        let backtrack = Backtrack.apply(to: spoken)
        if backtrack.removesPreviousPaste, let insertion = lastInsertion {
            _ = injector.remove(insertion)
        }
        if backtrack.tookBack { lastInsertion = nil }

        // The spoken command comes off the end, what is left is pasted, and
        // Return follows it. Read per transcription, like the filter, so a new
        // phrase applies to the next utterance.
        let command = settings.submitCommandEnabled
            ? SubmitCommand(phrase: settings.submitPhrase).apply(to: backtrack.text)
            : SubmitCommand.Result(text: backtrack.text, pressesReturn: false)
        if !command.text.isEmpty {
            appState.addTranscription(command.text)
            lastInsertion = injector.inject(text: command.text)
        }
        if command.pressesReturn {
            injector.pressReturn(afterPaste: !command.text.isEmpty)
            // Sent: there is nothing left in the field to take back.
            lastInsertion = nil
        }
        if backtrack.tookBack, command.text.isEmpty, !command.pressesReturn {
            showCancelled()
        }
    }

    /// The red flash in the menu bar and the overlay, with dictation carrying on.
    private func showCancelled() {
        appState.status = .ready
        appState.triggerCancelled()
    }
}
