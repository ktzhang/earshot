import Foundation
import NaturalLanguage

/// What language a transcription reads as, for an engine that cannot be held
/// to the user's selection.
///
/// Whisper is told which language to decode, so its output stays inside the
/// selection by construction. Parakeet takes at most a hint, and Cohere treats
/// the language it is given as one, so for both the selection is held to after
/// the fact, on the text. That is weaker than Whisper's detection, which sees
/// the audio, and unreliable on a couple of words — so a short or uncertain
/// answer is no answer, and the transcription is kept rather than dropped on a
/// guess.
enum TextLanguage {
    /// The transcription to hand back: `text` as it is, or nothing when it
    /// reads as a language outside `selected`.
    ///
    /// Dropping is what the user asked for by selecting languages at all;
    /// pasting Russian into a document from someone who selected English and
    /// Polish is the failure this exists to prevent.
    static func checked(_ text: String, selected: [String], hint: String?) -> Transcription {
        let spoken = of(text)
        if let spoken, !selected.isEmpty, !selected.contains(spoken) {
            return Transcription(text: "", language: spoken)
        }
        return Transcription(text: text, language: spoken ?? hint)
    }

    /// What language `text` reads as, or nil when it is too short to tell.
    static func of(_ text: String) -> String? {
        guard text.count >= minimumCharactersToJudge else { return nil }

        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              confidence >= minimumConfidence else {
            return nil
        }
        // Regional and script variants come back as "zh-Hans" or "pt-BR"; the
        // selection is in plain codes.
        return language.rawValue.split(separator: "-").first.map(String.init)
    }

    /// Below this, language detection is a coin toss — "thanks" and "okay" are
    /// several languages at once.
    private static let minimumCharactersToJudge = 25
    private static let minimumConfidence = 0.65
}
