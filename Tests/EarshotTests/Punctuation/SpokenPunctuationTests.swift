import XCTest
@testable import Earshot

/// `Specs/SpokenPunctuation.md`: what is said aloud and written down as words,
/// and what comes out — including the text Cohere Nano and Parakeet Ultra
/// actually produced for spoken punctuation.
final class SpokenPunctuationTests: XCTestCase {
    private func written(_ said: String) -> String { SpokenPunctuation.apply(to: said) }

    // MARK: - The list

    /// The table is the list the user reads in Settings, so every mark, said
    /// every way it can be said, has to write what the list shows for it.
    func testEveryMarkInTheListWritesItsExampleInEveryFormItCanBeSaid() {
        for mark in SpokenMark.all {
            for phrase in mark.phrases {
                let said = mark.said.replacingOccurrences(of: mark.phrases[0], with: phrase)
                XCTAssertEqual(written(said), mark.written, "\"\(phrase)\"")
            }
        }
    }

    func testNoPhraseIsInTheListTwice() {
        let phrases = SpokenMark.all.flatMap(\.phrases)
        XCTAssertEqual(Set(phrases).count, phrases.count)
    }

    // MARK: - What the models wrote

    /// Nano put its own commas around the command and a full stop after, and
    /// began "Question mark" with a capital as though it opened a sentence.
    func testTheModelsOwnPunctuationBesideACommandIsAbsorbed() {
        XCTAssertEqual(written("Hello, comma, how are you? Question mark."), "Hello, how are you?")
    }

    func testAMisheardWordIsLeftAlone() {
        XCTAssertEqual(written("Hello Kama, how are you? question mark."), "Hello Kama, how are you?")
    }

    func testCommandsInTheMiddleOfASentenceNeedNoHelpFromTheModel() {
        XCTAssertEqual(written("I think so period we should go ahead exclamation point."), "I think so. We should go ahead!")
        XCTAssertEqual(written("Note colon this is important semicolon really."), "Note: this is important; really.")
        XCTAssertEqual(written("First comma second comma and third period."), "First, second, and third.")
    }

    func testJoiningAndSpacedMarks() {
        XCTAssertEqual(written("It was well hyphen known dash I think."), "It was well-known - I think.")
        XCTAssertEqual(written("Well dot dot dot I am not sure."), "Well... I am not sure.")
    }

    func testQuotesAndBrackets() {
        XCTAssertEqual(written("He said open quote hello close quote period."), "He said \u{201C}hello\u{201D}.")
        XCTAssertEqual(written("Open parenthesis see below close parenthesis."), "(see below).")
        XCTAssertEqual(written("He said open quote hello end quote comma and left."), "He said \u{201C}hello\u{201D}, and left.")
    }

    /// After a bracket or a quote, the model's full stop is the sentence
    /// ending there, and stays; after a question mark it is a second ending.
    func testAFullStopAfterAClosingMarkIsTheSentencesOwn() {
        XCTAssertEqual(written("See open paren below close paren, thanks"), "See (below), thanks")
        XCTAssertEqual(written("Is it? Period"), "Is it.")
    }

    // MARK: - Spacing and capitals

    func testTheWordAfterASentenceEndOpensWithACapital() {
        XCTAssertEqual(written("Wait exclamation mark what happened question mark."), "Wait! What happened?")
        XCTAssertEqual(written("Hello. comma how are you"), "Hello, how are you")
        XCTAssertEqual(written("Review this pull request period send"), "Review this pull request. Send")
    }

    func testMarksThatTouchHaveNoSpaceBetween() {
        XCTAssertEqual(written("really question mark exclamation mark"), "really?!")
        XCTAssertEqual(written("say it open quote hello close quote"), "say it \u{201C}hello\u{201D}")
    }

    /// A command that is the whole utterance writes the bare mark, which the
    /// insertion's own spacing then sets against the word already in the field.
    func testACommandOnItsOwnIsTheBareMark() {
        XCTAssertEqual(written("Period."), ".")
        XCTAssertEqual(written("Question mark"), "?")
        XCTAssertEqual(written("comma how are you"), ", how are you")
    }

    func testAPauseBeforeAnOpeningMarkIsKept() {
        XCTAssertEqual(written("Hello, open paren see below close paren, thanks"), "Hello, (see below), thanks")
    }

    // MARK: - When a word is only a word

    func testAfterAnArticleOrAPossessiveACommandWordIsOrdinary() {
        for said in ["That was a comma splice and a colon problem.", "the period of time", "a dash of salt",
                     "your comma", "my period", "the semi colon key", "to a full stop"] {
            XCTAssertEqual(written(said), said, said)
        }
    }

    func testLiteralWritesTheWordItself() {
        XCTAssertEqual(written("say literal period"), "say period")
        XCTAssertEqual(written("Literal period"), "Period")
        XCTAssertEqual(written("the word literal comma"), "the word comma")
    }

    func testOnlyWholeWordsAreCommands() {
        XCTAssertEqual(written("Is that okay? Question marks and."), "Is that okay? Question marks and.")
        XCTAssertEqual(written("the commas, the periods"), "the commas, the periods")
    }

    func testTextWithNoCommandIsReturnedExactlyAsItCame() {
        for said in ["", "  ", "no marks here", "Hello,  world .  Fine?"] {
            XCTAssertEqual(written(said), said)
        }
    }

    /// Known: a command word used as a noun, without an article, converts —
    /// there is nothing in the text to tell "billing period" from a command,
    /// which is what "literal" and the setting are for.
    func testAKnownLimitIsDocumented() {
        XCTAssertEqual(written("The billing period ends tomorrow."), "The billing. Ends tomorrow.")
        XCTAssertEqual(written("The billing literal period ends tomorrow."), "The billing period ends tomorrow.")
    }
}
