import SwiftUI

/// What Earshot does around an utterance: while the user is talking, and once
/// they have finished.
///
/// A pane of its own because General is full — it holds the listening mode and
/// the transcription settings, and sits at the height a pane may grow to.
struct DictationSettingsView: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                // The explanation sits in the row with the toggle rather than in
                // the section's footer, which grouped forms render outside the
                // card — this keeps it attached to the control it describes.
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Mute sound while you talk", isOn: $settings.muteOutputWhileTalking)
                    Text("Silences other apps from the moment you start talking until your words are pasted. The first time, macOS asks for System Audio Recording permission; Earshot keeps none of that audio. On speakers, loud sound the microphone hears can count as talking.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("While You Talk")
            }
        }
        .formStyle(.grouped)
    }
}
