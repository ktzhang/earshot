import XCTest
@testable import Earshot

@MainActor
final class SettingsTests: EarshotTestCase {

    // B21 — defaults

    func testDefaultsWithEmptyStorage() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)

        XCTAssertEqual(settings.selectedLanguageCodes, ["en", "pl"])
        XCTAssertTrue(settings.showOverlay)
        XCTAssertTrue(settings.dictateOnLaunch)
        XCTAssertTrue(settings.stripAnnotations, "annotations are filtered unless the user opts out")
        XCTAssertTrue(settings.spaceInsertedText, "dictation is separated from what it lands next to unless the user opts out")
        XCTAssertFalse(settings.translateUnsupported, "translation is a choice, not something that happens by accident")
        XCTAssertEqual(settings.cancelWord, HotWord.defaultWord)
        XCTAssertNil(settings.listeningHotkey, "a default combination might already belong to the app the user is typing in")
        XCTAssertEqual(settings.listeningMode, .alwaysOn, "a fresh install listens in the background")
        XCTAssertFalse(settings.muteOutputWhileTalking, "silencing other apps reaches beyond Earshot, so it is the user's choice")
        XCTAssertEqual(settings.pauseBeforeInserting, BatchRules.defaultSilenceDuration, "the pause the engine has always waited for")
        XCTAssertFalse(settings.submitCommandEnabled, "sending messages by voice is the user's to turn on")
        XCTAssertEqual(settings.submitPhrase, "send")
        XCTAssertTrue(settings.dictionaryEntries.isEmpty)
        XCTAssertTrue(settings.spokenPunctuationEnabled, "spoken punctuation is on from the start, at the user's choice")
    }

    func testSpokenPunctuationRoundTripsWhenTurnedOff() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).spokenPunctuationEnabled = false

        XCTAssertFalse(AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).spokenPunctuationEnabled,
                       "a stored false is not a missing key")
    }

    func testTheDictionaryRoundTrips() {
        let defaults = makeDefaults()
        let entries = [DictionaryEntry(phrase: "Kevin Zhang"), DictionaryEntry(phrase: "btw", replacement: "by the way")]
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).dictionaryEntries = entries

        XCTAssertEqual(AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).dictionaryEntries, entries)
    }

    func testTheSubmitCommandRoundTrips() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        settings.submitCommandEnabled = true
        settings.submitPhrase = "send it"

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertTrue(reloaded.submitCommandEnabled)
        XCTAssertEqual(reloaded.submitPhrase, "send it")
    }

    func testPauseBeforeInsertingRoundTripsInRangeAndInTenths() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)

        settings.pauseBeforeInserting = 0.8
        XCTAssertEqual(AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).pauseBeforeInserting, 0.8)

        settings.pauseBeforeInserting = 1.2345
        XCTAssertEqual(settings.pauseBeforeInserting, 1.2, "the slider moves in tenths")

        settings.pauseBeforeInserting = 10
        XCTAssertEqual(settings.pauseBeforeInserting, 2.0, "past the end of the slider is its end")

        defaults.set(0.01, forKey: "pauseBeforeInserting")
        XCTAssertEqual(AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).pauseBeforeInserting, 0.3,
                       "a hand-edited value is brought back into range")
    }

    func testMuteWhileTalkingRoundTripsWhenTurnedOn() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).muteOutputWhileTalking = true

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertTrue(reloaded.muteOutputWhileTalking)
    }

    func testTranslateUnsupportedRoundTripsWhenTurnedOn() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).translateUnsupported = true

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertTrue(reloaded.translateUnsupported)
    }

    /// Off has to survive a relaunch, which a plain `bool(forKey:)` read would
    /// get wrong — it returns false for both "off" and "never set".
    func testStripAnnotationsRoundTripsWhenTurnedOff() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).stripAnnotations = false

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertFalse(reloaded.stripAnnotations)
    }

    func testSpaceInsertedTextRoundTripsWhenTurnedOff() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).spaceInsertedText = false

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertFalse(reloaded.spaceInsertedText)
    }

    func testListeningHotkeyRoundTripsThroughStorage() {
        let defaults = makeDefaults()
        let hotkey = ListeningHotkey(keyCode: 2, character: "d", modifiers: [.control, .option])
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).listeningHotkey = hotkey

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertEqual(reloaded.listeningHotkey, hotkey)
    }

    func testListeningModeRoundTripsThroughStorage() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).listeningMode = .holdToTalk

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertEqual(reloaded.listeningMode, .holdToTalk)
    }

    /// The mode is chosen and stored whether or not a combination is recorded:
    /// the first one recorded afterwards is held rather than pressed, with no
    /// second visit to settings.
    func testHoldToTalkIsStoredWithNoHotkeyRecorded() {
        let defaults = makeDefaults()
        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        first.listeningMode = .holdToTalk

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertEqual(reloaded.listeningMode, .holdToTalk)
        XCTAssertNil(reloaded.listeningHotkey)
    }

    /// Clearing the combination leaves the mode where it is — the row above is
    /// where a combination is given to the mode, not what chooses it.
    func testClearingTheHotkeyLeavesTheModeAlone() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.listeningMode = .holdToTalk
        settings.listeningHotkey = ListeningHotkey(keyCode: 2, character: "d", modifiers: [.control])

        settings.listeningHotkey = nil

        XCTAssertEqual(settings.listeningMode, .holdToTalk)
    }

    /// Clearing has to be storable in its own right: a hotkey the user removed
    /// must not come back on the next launch.
    func testClearedListeningHotkeyStaysCleared() {
        let defaults = makeDefaults()
        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        first.listeningHotkey = ListeningHotkey(keyCode: 2, character: "d", modifiers: [.control])
        first.listeningHotkey = nil

        XCTAssertNil(AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn).listeningHotkey)
    }

    func testDefaultCancelWordIsAlexa() {
        XCTAssertEqual(HotWord.defaultWord.modelValue, "alexa")
    }

    // B21 — persistence

    func testSettingsRoundTripThroughStorage() {
        let defaults = makeDefaults()

        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        first.selectedLanguageCodes = ["fr", "de"]
        first.showOverlay = false
        first.dictateOnLaunch = false
        // Deliberately not the default word — otherwise a failure to persist
        // would look identical to the fallback.
        first.cancelWord = HotWord.builtIn[1]

        let second = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)

        XCTAssertEqual(second.selectedLanguageCodes, ["fr", "de"])
        XCTAssertFalse(second.showOverlay)
        XCTAssertFalse(second.dictateOnLaunch)
        XCTAssertEqual(second.cancelWord, HotWord.builtIn[1])
    }

    func testTogglesPersistFalseRatherThanFallingBackToDefault() {
        let defaults = makeDefaults()

        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        first.showOverlay = false
        first.dictateOnLaunch = false

        // Both default to true, so a naive `bool(forKey:)` read of a missing key
        // is indistinguishable from a stored false. The object(forKey:) check is
        // what makes this work.
        let second = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertFalse(second.showOverlay)
        XCTAssertFalse(second.dictateOnLaunch)
    }

    // B21 — the dangerous edge: a persisted custom word whose file is gone

    func testMissingCustomCancelWordFallsBackToDefault() {
        let defaults = makeDefaults()
        let custom = HotWord.custom(path: tempDirectory.appendingPathComponent("gone.onnx").path,
                                    name: "Gone")

        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn + [custom])
        first.cancelWord = custom
        XCTAssertEqual(first.cancelWord, custom)

        // The model file has since been deleted, so it is no longer on offer.
        let second = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)

        XCTAssertEqual(second.cancelWord, HotWord.defaultWord,
                       "a dead model path would make the engine exit 1 on launch")
    }

    func testCustomCancelWordIsRestoredWhenStillInstalled() {
        let defaults = makeDefaults()
        let custom = HotWord.custom(path: tempDirectory.appendingPathComponent("mine.onnx").path,
                                    name: "Mine")

        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn + [custom])
        first.cancelWord = custom

        let second = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn + [custom])
        XCTAssertEqual(second.cancelWord, custom)
    }

    func testNoCancelWordIsRestored() {
        let defaults = makeDefaults()

        let first = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        first.cancelWord = nil

        let second = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertNil(second.cancelWord, "turning it off must not come back as Alexa on the next launch")
    }

    // Language catalog invariants the settings UI relies on

    func testLanguageCatalogHasNoDuplicateCodes() {
        let codes = RecognitionLanguage.all.map(\.code)
        XCTAssertEqual(Set(codes).count, codes.count)
    }

    func testSelectedLanguagesResolveAgainstTheCatalog() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["pl", "en", "not-a-language"]

        XCTAssertEqual(Set(settings.selectedLanguages.map(\.code)), ["en", "pl"])
    }

    // MARK: - The active model and the languages it constrains

    func testDefaultActiveModelIsCohereNano() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        XCTAssertEqual(settings.activeModelID, ModelCatalog.cohereTranscribe2Nano.id)
        XCTAssertEqual(settings.activeModel, ModelCatalog.cohereTranscribe2Nano)
    }

    func testActiveModelRoundTripsThroughStorage() {
        let defaults = makeDefaults()
        AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
            .activeModelID = ModelCatalog.whisperSmall.id

        let reloaded = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertEqual(reloaded.activeModel, ModelCatalog.whisperSmall)
    }

    /// A stored id for a model that no longer exists must not leave the app with
    /// nothing to transcribe with.
    func testAnUnknownStoredModelFallsBackToTheDefault() {
        let defaults = makeDefaults()
        defaults.set("whisper-from-a-later-version", forKey: "activeTranscriptionModel")

        let settings = AppSettings(defaults: defaults, availableHotWords: HotWord.builtIn)
        XCTAssertEqual(settings.activeModel, ModelCatalog.defaultModel)
    }

    /// A multilingual model uses the selection as it stands.
    func testEverySelectedLanguageIsUsedByAMultilingualModel() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["en", "pl"]

        XCTAssertEqual(settings.effectiveLanguageCodes, ["en", "pl"])
        XCTAssertTrue(settings.unsupportedSelectedLanguages.isEmpty)
    }

    /// Activating an English-only model narrows what is in use — and says which
    /// language it dropped, rather than silently transcribing Polish as English.
    func testAnEnglishOnlyModelNarrowsTheLanguagesInUse() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["en", "pl"]
        settings.activeModelID = ModelCatalog.whisperBaseEnglish.id

        XCTAssertEqual(settings.effectiveLanguageCodes, ["en"])
        XCTAssertEqual(settings.unsupportedSelectedLanguages.map(\.code), ["pl"])
    }

    /// The selection itself is never edited, so going back to a multilingual
    /// model brings the language back without the user reselecting it.
    func testTheNarrowedLanguageComesBackWithAMultilingualModel() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["en", "pl"]
        settings.activeModelID = ModelCatalog.whisperBaseEnglish.id
        XCTAssertEqual(settings.effectiveLanguageCodes, ["en"])

        settings.activeModelID = ModelCatalog.whisperBase.id

        XCTAssertEqual(settings.selectedLanguageCodes, ["en", "pl"], "the stored selection was never edited")
        XCTAssertEqual(settings.effectiveLanguageCodes, ["en", "pl"])
    }

    /// The narrowing is not Whisper's alone — Parakeet's English-only build
    /// constrains the selection the same way.
    func testAnEnglishOnlyParakeetModelNarrowsTheLanguagesToo() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["en", "pl"]
        settings.activeModelID = ModelCatalog.parakeetV2.id

        XCTAssertEqual(settings.effectiveLanguageCodes, ["en"])
        XCTAssertEqual(settings.unsupportedSelectedLanguages.map(\.code), ["pl"])

        settings.activeModelID = ModelCatalog.parakeetV3.id
        XCTAssertEqual(settings.effectiveLanguageCodes, ["en", "pl"], "v3 speaks both")
    }

    /// Only Whisper can translate, and the General pane keys the row off this.
    func testOnlyWhisperReportsThatItCanTranslate() {
        XCTAssertTrue(TranscriptionEngineKind.whisper.canTranslate)
        XCTAssertFalse(TranscriptionEngineKind.parakeet.canTranslate)
    }

    /// Selecting only languages the model cannot do must still leave the engine
    /// something to decode with.
    func testAModelWithNoSelectedLanguageInCommonFallsBackToOneItSupports() {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.selectedLanguageCodes = ["pl", "de"]
        settings.activeModelID = ModelCatalog.whisperBaseEnglish.id

        XCTAssertEqual(settings.effectiveLanguageCodes, ["en"])
    }

}
