import XCTest
@testable import Earshot

/// `Specs/TranscriptionModel.md`, speech outside the selected languages: the
/// check Parakeet and Cohere share, on the text alone, so it runs without a
/// model.
final class TextLanguageTests: XCTestCase {
    private let english = "The quick brown fox jumps over the lazy dog."
    private let polish = "Dzień dobry, to jest test rozpoznawania mowy po polsku."

    func testReadsTheLanguageOfASentence() {
        XCTAssertEqual(TextLanguage.of(english), "en")
        XCTAssertEqual(TextLanguage.of(polish), "pl")
    }

    /// A couple of words are several languages at once.
    func testTooShortATextIsNotJudged() {
        XCTAssertNil(TextLanguage.of("Hello."))
    }

    func testTextOutsideTheSelectionIsDropped() {
        XCTAssertEqual(TextLanguage.checked(polish, selected: ["en"], hint: "en"),
                       Transcription(text: "", language: "pl"))
    }

    func testTextInsideTheSelectionIsKept() {
        XCTAssertEqual(TextLanguage.checked(polish, selected: ["en", "pl"], hint: nil),
                       Transcription(text: polish, language: "pl"))
    }

    /// Dropping what someone said on a guess is worse than the occasional
    /// stray line, so text too short to judge is kept, under the hint.
    func testTextTooShortToJudgeIsKept() {
        XCTAssertEqual(TextLanguage.checked("Hello.", selected: ["pl"], hint: "pl"),
                       Transcription(text: "Hello.", language: "pl"))
    }

    func testWithNothingSelectedEverythingIsKept() {
        XCTAssertEqual(TextLanguage.checked(polish, selected: [], hint: nil).text, polish)
    }
}
