# Spoken Punctuation

Saying a mark of punctuation aloud writes the mark: "is that right question
mark" is pasted as "is that right?". It is on from the start, in **Settings…
→ Dictation**, and works on every model's text — none of them writes the
symbol itself; they write the words, and sometimes punctuation of their own
beside them.

English only: the words said are English, and other languages are unaffected.

## What can be said

**Settings… → Dictation → Punctuation → Supported Punctuation…** lists these
with an example of each. The list and the converter read the same table, so
what it shows is what works.

| Say | Writes | Sits |
|---|---|---|
| period, full stop | `.` | against the word before it |
| comma | `,` | against the word before it |
| question mark | `?` | against the word before it |
| exclamation mark, exclamation point | `!` | against the word before it |
| colon | `:` | against the word before it |
| semicolon, semi colon | `;` | against the word before it |
| ellipsis, dot dot dot | `...` | against the word before it |
| close parenthesis, close paren | `)` | against the word before it |
| close quote, end quote | `”` | against the word before it |
| open parenthesis, open paren | `(` | against the word after it |
| open quote | `“` | against the word after it |
| hyphen | `-` | against the words either side: well-known |
| dash | `-` | a space either side: wait - what |

The ellipsis is three full stops and quotes are curly, because the insertion's
own spacing sets a `…` apart from the word before it and cannot tell a
straight `"` that opens from one that closes — `Specs/Spacing.md`.

New line and new paragraph are not on the list: pasting a newline into a
terminal runs what is typed there.

## Writes the mark

1. Say "Is that right question mark".

Assert: "Is that right?" is pasted, with no space before the question mark.

1. Say "I think so period we should go ahead exclamation point".

Assert: "I think so. We should go ahead!" — the word after a full stop, question
mark or exclamation mark opens with a capital.

1. Say "Note colon this is important semicolon really".

Assert: "Note: this is important; really."

1. Say "He said open quote hello close quote".

Assert: `He said “hello”` — a space before the opening quote, none after it, and
none before the closing one.

## Absorbs the punctuation the model adds beside a command

The model often writes its own punctuation next to a command, and begins the
command with a capital as though it opened a sentence: "Hello, comma, how are
you? Question mark."

Assert: that is pasted as "Hello, how are you?".
Assert: the model's punctuation next to a command is dropped, so the command
is what is written — before it, and after it.
Assert: after a closing parenthesis or quote the model's own punctuation
stays, because it ends the sentence there: "See (below), thanks".
Assert: before an opening mark it stays too: "Hello, (see below)".

## When a word is only a word

Assert: after "a", "an", "the", "my", "your", "our", "their" or "its" a command
word is left alone — "a comma splice", "the period", "a dash of salt" — since
none of them can end a clause.
Assert: "literal" before a command word writes the word, and goes itself:
"say literal period" is pasted as "say period".
Assert: only whole words count: "commas" and "question marks" are words.

Known limit: a command word used as a noun with nothing in front of it to tell
— "billing period", "time period" — is converted. Say "literal" before it, or
turn the setting off.

## Order

Assert: spoken punctuation runs after the annotation filter, before the
dictionary and before the send command — `Specs/Dictionary.md`,
`Specs/SubmitCommand.md`.
Assert: a dictionary snippet that holds one of these words is pasted exactly as
written: the dictionary runs second.
Assert: "Review this pull request period send" pastes "Review this pull
request." and presses Return, with the send command turned on — the full stop
it writes is what sets the command apart.

## Turning it off

1. Turn off **Say punctuation aloud**.
2. Say "Is that right question mark".

Assert: "Is that right question mark" is pasted as it was said.
Assert: the change applies from the next utterance, without stopping dictation
or reloading the model.
