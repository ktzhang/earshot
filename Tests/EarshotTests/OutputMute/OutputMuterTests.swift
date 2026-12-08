import XCTest
@testable import Earshot

/// `Specs/MuteWhileTalking.md`, against a stand-in for the other apps' sound:
/// the tap itself needs System Audio Recording permission and something
/// playing, and what is decided here is when to use it.
@MainActor
final class OutputMuterTests: EarshotTestCase {
    private final class FakeSound: OtherAppsSound {
        /// False is the permission refused: the tap cannot silence anything.
        var allowed = true
        private(set) var isSilent = false
        private(set) var silenceCount = 0

        func silence() -> Bool {
            guard allowed else { return false }
            silenceCount += 1
            isSilent = true
            return true
        }

        func unsilence() {
            isSilent = false
        }
    }

    private struct Harness {
        let appState: AppState
        let settings: AppSettings
        let sound: FakeSound
        let muter: OutputMuter
    }

    /// The setting is given before the muter exists, so a harness that starts
    /// on has not been through the asking that turning it on does.
    private func makeHarness(on: Bool = true) -> Harness {
        let settings = AppSettings(defaults: makeDefaults(), availableHotWords: HotWord.builtIn)
        settings.muteOutputWhileTalking = on
        let appState = AppState()
        let sound = FakeSound()
        let muter = OutputMuter(appState: appState, settings: settings, sound: sound)
        appState.status = .ready
        return Harness(appState: appState, settings: settings, sound: sound, muter: muter)
    }

    func testSilencesWhileTalkingAndLetsTheSoundBackOncePasted() {
        let harness = makeHarness()
        XCTAssertFalse(harness.sound.isSilent)

        harness.appState.status = .listening
        XCTAssertTrue(harness.sound.isSilent, "speech starting silences the other apps")

        harness.appState.status = .transcribing
        XCTAssertTrue(harness.sound.isSilent, "the utterance is not over until it is pasted")

        harness.appState.status = .ready
        XCTAssertFalse(harness.sound.isSilent, "the paste gives the sound back")
    }

    func testDoesNothingWhileOff() {
        let harness = makeHarness(on: false)

        harness.appState.status = .listening

        XCTAssertFalse(harness.sound.isSilent)
        XCTAssertEqual(harness.sound.silenceCount, 0)
    }

    /// Cancelled, stopped, failed or reloading: none of them leaves the other
    /// apps silent.
    func testEveryWayOutOfTheUtteranceLetsTheSoundBack() {
        for ending in [EngineStatus.idle, .stopped, .error, .loading] {
            let harness = makeHarness()

            harness.appState.status = .listening
            harness.appState.status = ending

            XCTAssertFalse(harness.sound.isSilent, "still silent after \(ending)")
        }
    }

    func testTurningItOffMidUtteranceLetsTheSoundBackAtOnce() {
        let harness = makeHarness()
        harness.appState.status = .listening

        harness.settings.muteOutputWhileTalking = false

        XCTAssertFalse(harness.sound.isSilent)
        XCTAssertFalse(harness.muter.isSilencing)
    }

    /// The permission dialog comes up the first time the tap is used. Turning
    /// the setting on is where the user expects it, rather than under their
    /// next sentence, where it would take the focus the paste was meant for.
    func testTurningItOnAsksForThePermissionThereAndThen() {
        let harness = makeHarness(on: false)

        harness.settings.muteOutputWhileTalking = true

        XCTAssertEqual(harness.sound.silenceCount, 1, "the tap is used once, to ask")
        XCTAssertFalse(harness.sound.isSilent, "and the sound is back straight away")
    }

    func testARefusedPermissionLeavesNothingToUndo() {
        let harness = makeHarness()
        harness.sound.allowed = false

        harness.appState.status = .listening
        XCTAssertFalse(harness.muter.isSilencing)

        harness.appState.status = .ready
        XCTAssertFalse(harness.sound.isSilent)
    }

    func testSpeechStartingAgainMidUtteranceSilencesOnce() {
        let harness = makeHarness()

        harness.appState.status = .listening
        harness.appState.status = .listening

        XCTAssertEqual(harness.sound.silenceCount, 1)
    }
}
