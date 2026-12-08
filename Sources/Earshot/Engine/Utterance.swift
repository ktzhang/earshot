import Foundation

/// One utterance as it is recorded: the audio so far, whether speech has
/// started, and how long the quiet at its end has lasted.
///
/// Apart from the loop that feeds it, so that where an utterance starts and
/// ends — `BatchRules` applied chunk by chunk — can be read, and tested,
/// without a microphone.
struct Utterance {
    enum Step: Equatable {
        /// Nothing to report: still quiet before speech, or still speaking.
        case recording
        /// The chunk just added is the first to carry speech.
        case speechStarted
        /// The quiet after speech has lasted as long as the pause asked for.
        case ended
    }

    private(set) var chunks: [[Float]] = []
    private(set) var heardSpeech = false
    private var quietChunks = 0

    /// Whether the utterance has reached the length a batch may run to.
    var isFull: Bool { chunks.count >= BatchRules.maxChunks }

    var audio: [Float] { chunks.flatMap { $0 } }

    /// - Parameter pause: how much quiet after speech ends the utterance, in
    ///   seconds — **Pause before inserting**.
    mutating func add(_ chunk: [Float], pause: Double) -> Step {
        chunks.append(chunk)
        let quiet = BatchRules.isSilent(chunk, afterSpeech: heardSpeech)

        if !quiet, !heardSpeech {
            heardSpeech = true
            return .speechStarted
        }
        guard heardSpeech else {
            // Until speech starts, only the pre-roll is kept.
            if chunks.count > BatchRules.preRollChunks { chunks.removeFirst() }
            return .recording
        }
        guard quiet else {
            quietChunks = 0
            return .recording
        }
        quietChunks += 1
        return quietChunks >= BatchRules.silenceChunks(for: pause) ? .ended : .recording
    }
}
