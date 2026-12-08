import Combine
import Foundation

/// Silences every other app while the user is talking, when they have asked
/// for it, and lets the sound back once what they said has been pasted.
///
/// Driven by `AppState.status` alone, the way the overlay is: speech starting
/// is `.listening`, `.transcribing` is still the same utterance, and anything
/// after it means the utterance is over — pasted, cancelled, stopped or
/// failed. `Specs/MuteWhileTalking.md`.
@MainActor
final class OutputMuter {
    private let appState: AppState
    private let settings: AppSettings
    private let sound: OtherAppsSound
    private var cancellables = Set<AnyCancellable>()

    /// Whether other apps are silenced right now.
    private(set) var isSilencing = false

    /// - Parameter sound: the other apps' sound; tests pass a fake.
    init(appState: AppState,
         settings: AppSettings? = nil,
         sound: OtherAppsSound? = nil) {
        self.appState = appState
        // Resolved here rather than as a default argument: `AppSettings.shared`
        // is main actor isolated and a default argument is not.
        self.settings = settings ?? .shared
        self.sound = sound ?? OtherApps.sound()
        observe()
    }

    /// Let the sound back through, if it was silenced.
    func unmute() {
        guard isSilencing else { return }
        isSilencing = false
        sound.unsilence()
    }

    private func observe() {
        // Synchronous rather than hopped onto a task: `AppState` publishes on
        // the main actor, and a hop would let a quick listening-then-ready land
        // in either order.
        appState.$status
            .sink { [weak self] status in
                MainActor.assumeIsolated { self?.statusChanged(status) }
            }
            .store(in: &cancellables)

        settings.$muteOutputWhileTalking
            .dropFirst()
            .sink { [weak self] isOn in
                MainActor.assumeIsolated { self?.settingChanged(isOn) }
            }
            .store(in: &cancellables)
    }

    private func statusChanged(_ status: EngineStatus) {
        switch status {
        case .listening:
            guard settings.muteOutputWhileTalking, !isSilencing else { return }
            isSilencing = sound.silence()
        case .transcribing:
            // The same utterance: what was said has not been pasted yet.
            break
        case .stopped, .loading, .idle, .ready, .error:
            unmute()
        }
    }

    private func settingChanged(_ isOn: Bool) {
        guard isOn else {
            // Off mid-utterance gives the sound back now, rather than after a
            // paste the user has stopped asking it to wait for.
            unmute()
            return
        }
        // macOS asks for System Audio Recording the first time the tap is read.
        // Asked here, where the user has just flipped the switch, rather than
        // under their next sentence — where the dialog would take the focus
        // the transcription was about to be pasted into.
        guard !isSilencing, sound.silence() else { return }
        sound.unsilence()
    }
}
