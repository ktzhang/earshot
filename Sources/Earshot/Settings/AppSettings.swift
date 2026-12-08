import Foundation

/// Every preference the app keeps, backed by `UserDefaults`.
///
/// One published property per setting, so a view binds to it directly and
/// `AppDelegate` observes the two that need the engine rebuilt.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let defaultLanguageCodes: Set<String> = ["en", "pl"]

    private let languagesKey = "selectedLanguages"
    private let activeModelKey = "activeTranscriptionModel"
    private let overlayKey = "showOverlay"
    private let dictateOnLaunchKey = "dictateOnLaunch"
    private let listeningHotkeyKey = "listeningHotkey"
    private let listeningModeKey = "listeningMode"
    private let cancelWordKey = "cancelWord"
    private let stripAnnotationsKey = "stripTranscriptionAnnotations"
    private let translateUnsupportedKey = "translateUnsupportedLanguages"
    private let spaceInsertedTextKey = "addSpacesAroundInsertedText"
    private let matchSentenceCaseKey = "matchSentenceCase"
    private let muteOutputWhileTalkingKey = "muteOutputWhileTalking"
    private let pauseBeforeInsertingKey = "pauseBeforeInserting"
    private let submitCommandEnabledKey = "submitCommandEnabled"
    private let submitPhraseKey = "submitPhrase"
    private let dictionaryEntriesKey = "dictionaryEntries"
    private let spokenPunctuationKey = "spokenPunctuationEnabled"

    /// The phrase a fresh install listens for to press Return.
    static let defaultSubmitPhrase = "send"

    private let defaults: UserDefaults

    @Published var selectedLanguageCodes: Set<String> {
        didSet {
            let array = Array(selectedLanguageCodes)
            defaults.set(array, forKey: languagesKey)
        }
    }

    /// Which model transcribes. Stored by id rather than by variant so the
    /// stored value survives a variant being renamed under it.
    @Published var activeModelID: String {
        didSet {
            defaults.set(activeModelID, forKey: activeModelKey)
        }
    }

    @Published var showOverlay: Bool {
        didSet {
            defaults.set(showOverlay, forKey: overlayKey)
        }
    }

    @Published var dictateOnLaunch: Bool {
        didSet {
            defaults.set(dictateOnLaunch, forKey: dictateOnLaunchKey)
        }
    }

    /// The combination that starts and stops listening from any app, or none.
    ///
    /// Nothing on a fresh install, deliberately: any combination shipped as a
    /// default might already belong to the app the user is typing in, and a
    /// hotkey in the way is worse than one they have to record.
    ///
    /// Applies live, like `showOverlay`. Changing it re-registers the tap and
    /// reloads nothing.
    @Published var listeningHotkey: ListeningHotkey? {
        didSet {
            if let listeningHotkey {
                defaults.set(listeningHotkey.stored, forKey: listeningHotkeyKey)
            } else {
                defaults.removeObject(forKey: listeningHotkeyKey)
            }
        }
    }

    /// Whether the hotkey toggles listening or is held for the length of an
    /// utterance.
    ///
    /// Applies live and reloads nothing: the engine is built from the language
    /// set, the cancel word and the model, and this is none of them. What it
    /// does change is who ends a session, so `AppDelegate` stops whatever is
    /// running when it changes — the release ends only what a hold started,
    /// and hold to talk has no **Stop Listening** to reach a session with.
    @Published var listeningMode: ListeningMode {
        didSet {
            defaults.set(listeningMode.rawValue, forKey: listeningModeKey)
        }
    }

    /// The word that discards the batch being dictated, or none.
    ///
    /// None is stored as an empty string rather than by removing the key: an
    /// absent key is a fresh install, which gets Alexa.
    @Published var cancelWord: HotWord? {
        didSet {
            defaults.set(cancelWord?.modelValue ?? Self.noCancelWord, forKey: cancelWordKey)
        }
    }

    /// What `cancelWord` is stored as when it is none. Neither a built-in
    /// word's name nor a custom word's absolute path can be empty.
    private static let noCancelWord = ""

    /// Whether to drop Whisper's parenthesised descriptions of non-speech —
    /// `(coughing)` and the like — instead of pasting them.
    ///
    /// Unlike the language set and the cancel word, this one applies live: it
    /// is read on every transcription rather than baked into the engine, so
    /// toggling it does not reload any models.
    @Published var stripAnnotations: Bool {
        didSet {
            defaults.set(stripAnnotations, forKey: stripAnnotationsKey)
        }
    }

    /// Whether to separate what is pasted from what is already in the field —
    /// a space before it, and one after it as well when it lands mid-sentence.
    ///
    /// Applies live, like `stripAnnotations`: it is read on every insertion
    /// rather than baked into anything, so toggling it reloads nothing.
    @Published var spaceInsertedText: Bool {
        didSet {
            defaults.set(spaceInsertedText, forKey: spaceInsertedTextKey)
        }
    }

    /// Whether to case the front of an insertion to suit the sentence it is
    /// joining — lower where it continues one, a capital where it starts one
    /// or where the field will not say.
    ///
    /// Applies live, like `spaceInsertedText`, and read on the same insertion:
    /// both settings work off one read of the field.
    @Published var matchSentenceCase: Bool {
        didSet {
            defaults.set(matchSentenceCase, forKey: matchSentenceCaseKey)
        }
    }

    /// Whether speech in a language the user did not select is translated to
    /// English. A selected language is never translated, whatever this says.
    ///
    /// Off by default — the point of the setting is to make translation a
    /// choice rather than something that happens by accident.
    @Published var translateUnsupported: Bool {
        didSet {
            defaults.set(translateUnsupported, forKey: translateUnsupportedKey)
        }
    }

    /// Whether the Mac's sound is muted from when the user starts talking until
    /// what they said is pasted.
    ///
    /// Off by default: it reaches beyond Earshot, to whatever else is playing.
    /// Applies live — `OutputMuter` reads it as each utterance starts, and
    /// turning it off mid-utterance gives the sound back at once.
    @Published var muteOutputWhileTalking: Bool {
        didSet {
            defaults.set(muteOutputWhileTalking, forKey: muteOutputWhileTalkingKey)
        }
    }

    /// How long the user has to stay quiet, in seconds, before what they said
    /// is transcribed and pasted.
    ///
    /// Applies live, like `translateUnsupported`: pushed into the engine for its
    /// next pause, never a restart. Kept to `BatchRules.silenceDurationRange`
    /// in tenths, whatever is written to it.
    @Published var pauseBeforeInserting: Double {
        didSet {
            let valid = BatchRules.validSilenceDuration(pauseBeforeInserting)
            if pauseBeforeInserting != valid {
                pauseBeforeInserting = valid
            }
            defaults.set(pauseBeforeInserting, forKey: pauseBeforeInsertingKey)
        }
    }

    /// Whether saying `submitPhrase` at the end of an utterance, apart from it,
    /// presses Return after the paste — `Specs/SubmitCommand.md`.
    ///
    /// Off by default: it sends messages, and that is for the user to choose.
    /// Applies live — read on every transcription.
    @Published var submitCommandEnabled: Bool {
        didSet {
            defaults.set(submitCommandEnabled, forKey: submitCommandEnabledKey)
        }
    }

    /// The phrase itself, as the user typed it; matched without regard to case
    /// or punctuation. An empty one presses nothing.
    @Published var submitPhrase: String {
        didSet {
            defaults.set(submitPhrase, forKey: submitPhraseKey)
        }
    }

    /// The user's words: spellings and replacements applied to every
    /// transcription before it is pasted — `Specs/Dictionary.md`. Applies
    /// live, read on every transcription.
    @Published var dictionaryEntries: [DictionaryEntry] {
        didSet {
            defaults.set(try? JSONEncoder().encode(dictionaryEntries), forKey: dictionaryEntriesKey)
        }
    }

    /// Whether saying "question mark", "comma" and the rest writes the mark
    /// itself — `Specs/SpokenPunctuation.md`.
    ///
    /// On by default, at the user's choice. Applies live, read on every
    /// transcription.
    @Published var spokenPunctuationEnabled: Bool {
        didSet {
            defaults.set(spokenPunctuationEnabled, forKey: spokenPunctuationKey)
        }
    }

    var selectedLanguages: [RecognitionLanguage] {
        RecognitionLanguage.all.filter { selectedLanguageCodes.contains($0.code) }
    }

    var activeModel: TranscriptionModel {
        ModelCatalog.model(id: activeModelID) ?? ModelCatalog.defaultModel
    }

    /// The languages the engine is actually given: the user's selection,
    /// narrowed to what the active model can transcribe.
    ///
    /// The selection itself is never narrowed. A model that cannot do Polish
    /// makes Polish inert, not forgotten — activating a multilingual model
    /// again brings it back without the user reselecting it, which is the whole
    /// reason these are two properties rather than one.
    var effectiveLanguageCodes: Set<String> {
        let supported = selectedLanguageCodes.filter { activeModel.supports($0) }
        guard supported.isEmpty else { return supported }
        // Every selected language is unsupported, so fall back to what the
        // model does have rather than handing the engine nothing.
        return Set(activeModel.supportedLanguages.prefix(1).map(\.code))
    }

    /// Selected languages this model cannot transcribe. What the pane tells the
    /// user about after activating an English-only model.
    var unsupportedSelectedLanguages: [RecognitionLanguage] {
        RecognitionLanguage.all.filter {
            selectedLanguageCodes.contains($0.code) && !activeModel.supports($0.code)
        }
    }

    /// - Parameters:
    ///   - defaults: storage to read and write. Tests pass a throwaway suite.
    ///   - availableHotWords: the words a persisted cancel word can resolve
    ///     against. Defaults to whatever is installed.
    init(defaults: UserDefaults = .standard, availableHotWords: [HotWord]? = nil) {
        self.defaults = defaults

        if let saved = defaults.stringArray(forKey: languagesKey) {
            selectedLanguageCodes = Set(saved)
        } else {
            selectedLanguageCodes = Self.defaultLanguageCodes
        }
        // Read as objects for the toggles that default to on: `bool(forKey:)`
        // reads a missing key and a stored false alike, and would turn every
        // one the user switched off back on.
        showOverlay = defaults.object(forKey: overlayKey) as? Bool ?? true
        dictateOnLaunch = defaults.object(forKey: dictateOnLaunchKey) as? Bool ?? true
        stripAnnotations = defaults.object(forKey: stripAnnotationsKey) as? Bool ?? true
        spaceInsertedText = defaults.object(forKey: spaceInsertedTextKey) as? Bool ?? true
        matchSentenceCase = defaults.object(forKey: matchSentenceCaseKey) as? Bool ?? true
        submitCommandEnabled = defaults.bool(forKey: submitCommandEnabledKey)
        submitPhrase = defaults.string(forKey: submitPhraseKey) ?? Self.defaultSubmitPhrase
        spokenPunctuationEnabled = defaults.object(forKey: spokenPunctuationKey) as? Bool ?? true
        dictionaryEntries = defaults.data(forKey: dictionaryEntriesKey)
            .flatMap { try? JSONDecoder().decode([DictionaryEntry].self, from: $0) } ?? []
        translateUnsupported = defaults.bool(forKey: translateUnsupportedKey)
        muteOutputWhileTalking = defaults.bool(forKey: muteOutputWhileTalkingKey)
        pauseBeforeInserting = BatchRules.validSilenceDuration(
            defaults.object(forKey: pauseBeforeInsertingKey) as? Double ?? BatchRules.defaultSilenceDuration)
        listeningHotkey = defaults.dictionary(forKey: listeningHotkeyKey)
            .flatMap(ListeningHotkey.init(stored:))
        listeningMode = defaults.string(forKey: listeningModeKey)
            .flatMap(ListeningMode.init(rawValue:)) ?? .alwaysOn
        activeModelID = defaults.string(forKey: activeModelKey) ?? ModelCatalog.defaultModel.id
        switch defaults.string(forKey: cancelWordKey) {
        case nil:
            cancelWord = HotWord.defaultWord
        case Self.noCancelWord?:
            cancelWord = nil
        case let saved?:
            let candidates = availableHotWords ?? HotWordService.shared.allHotWords
            cancelWord = candidates.first { $0.modelValue == saved } ?? HotWord.defaultWord
        }
    }
}
