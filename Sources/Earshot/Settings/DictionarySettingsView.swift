import SwiftUI

/// The user's words: what they say, and what to write instead —
/// `Specs/Dictionary.md`.
struct DictionarySettingsView: View {
    @ObservedObject private var settings = AppSettings.shared

    /// What the last import came to, shown beside the button until the pane
    /// closes.
    @State private var importOutcome: String?

    var body: some View {
        Form {
            Section {
                if settings.dictionaryEntries.isEmpty {
                    Text("No words yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach($settings.dictionaryEntries) { $entry in
                    HStack(spacing: 8) {
                        TextField("When I say", text: $entry.phrase)
                            .labelsHidden()
                        Image(systemName: "arrow.right")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("Write (blank: spelling only)", text: $entry.replacement)
                            .labelsHidden()
                        Button {
                            settings.dictionaryEntries.removeAll { $0.id == entry.id }
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Remove \(entry.phrase)")
                        .accessibilityLabel("Remove \(entry.phrase)")
                    }
                }
                HStack {
                    Button("Add Word") {
                        settings.dictionaryEntries.append(DictionaryEntry(phrase: ""))
                    }
                    if WisprFlowDictionary.isAvailable {
                        Button("Import from Wispr Flow", action: importFromWisprFlow)
                    }
                    Spacer()
                    if let importOutcome {
                        Text(importOutcome)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                // The explanation sits inside the card, with the list it
                // describes, rather than in a footer grouped forms draw outside.
                Text("Leave Write blank to fix how a name or word is spelled: kevin zhang becomes Kevin Zhang. Fill it in to write something else when you say the phrase: btw → by the way, or a whole snippet. Used on every model's text.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("When I Say → Write")
            }
        }
        .formStyle(.grouped)
    }

    private func importFromWisprFlow() {
        do {
            let merged = settings.dictionaryEntries.adding(try WisprFlowDictionary.entries())
            settings.dictionaryEntries = merged.entries
            importOutcome = merged.added == 0
                ? "Nothing new to import"
                : "Imported \(merged.added) \(merged.added == 1 ? "word" : "words")"
        } catch {
            importOutcome = error.localizedDescription
        }
    }
}
