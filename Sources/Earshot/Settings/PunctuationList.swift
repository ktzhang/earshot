import SwiftUI

/// Every mark that can be said aloud, and what it writes — read from the same
/// table the converter uses, so the list cannot promise what does not work.
///
/// A popover rather than a section of the pane, for the reason the language
/// list is one: it is long, and read once.
struct PunctuationList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Supported Punctuation")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("Say").foregroundStyle(.secondary)
                    Text("Writes").foregroundStyle(.secondary)
                    Text("Example").foregroundStyle(.secondary)
                }
                .font(.caption)
                ForEach(SpokenMark.all) { mark in
                    GridRow {
                        Text(mark.phrases.joined(separator: ", "))
                        Text(mark.symbol)
                            .font(.system(.body, design: .monospaced))
                        Text(mark.written)
                            .font(.system(.callout, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Say \(mark.phrases.joined(separator: " or ")). Example: \(mark.said).")
                }
            }

            Text("Say \u{201C}literal\u{201D} first to write a word as a word: \u{201C}literal period\u{201D}. After \u{201C}a\u{201D}, \u{201C}the\u{201D}, \u{201C}my\u{201D}, \u{201C}your\u{201D}, \u{201C}our\u{201D}, \u{201C}their\u{201D} or \u{201C}its\u{201D} it is left alone too: \u{201C}a comma splice\u{201D}. English only.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 440)
    }
}
