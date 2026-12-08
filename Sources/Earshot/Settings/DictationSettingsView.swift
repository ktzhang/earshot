import SwiftUI

/// What Earshot does around an utterance: while the user is talking, and once
/// they have finished.
///
/// A pane of its own because General is full — it holds the listening mode and
/// the transcription settings, and sits at the height a pane may grow to.
struct DictationSettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var showingPunctuation = false

    var body: some View {
        Form {
            Section {
                // Each explanation sits in the row with its control rather than
                // in the section's footer, which grouped forms render outside the
                // card — this keeps it attached to the control it describes.
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Pause before inserting")
                        Spacer()
                        Text(Self.seconds(settings.pauseBeforeInserting))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $settings.pauseBeforeInserting, in: BatchRules.silenceDurationRange, step: 0.1)
                        .accessibilityLabel("Pause before inserting")
                        .accessibilityValue(Self.seconds(settings.pauseBeforeInserting, spokenUnit: true))
                    Text("How long you stay quiet before what you said is pasted. Shorter pastes sooner, but a breath mid-sentence can split it in two.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Press Return when you say the command", isOn: $settings.submitCommandEnabled)
                    TextField("Command", text: $settings.submitPhrase, prompt: Text(AppSettings.defaultSubmitPhrase))
                        .disabled(!settings.submitCommandEnabled)
                    Text("Say it at the end, after a short pause — \"…this PR. Send.\" — and the rest is pasted, then Return is pressed. Run into a sentence, like \"ready to send\", it is just a word.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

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

            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Say punctuation aloud", isOn: $settings.spokenPunctuationEnabled)
                    Text("Say \u{201C}comma\u{201D}, \u{201C}period\u{201D}, \u{201C}question mark\u{201D} and more to write the symbol: \u{201C}is that right question mark\u{201D} becomes \u{201C}is that right?\u{201D}")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Supported Punctuation\u{2026}") { showingPunctuation = true }
                        .popover(isPresented: $showingPunctuation, arrowEdge: .bottom) {
                            PunctuationList()
                        }
                }
            } header: {
                Text("Punctuation")
            }
        }
        .formStyle(.grouped)
    }

    /// "1.5 s" beside the slider; "1.5 seconds" for VoiceOver.
    private static func seconds(_ value: Double, spokenUnit: Bool = false) -> String {
        String(format: spokenUnit ? "%.1f seconds" : "%.1f s", value)
    }
}
