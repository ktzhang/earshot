# Cancelling

Two ways to take back what was just said. **Esc** throws away the utterance
being heard or transcribed. Saying **"scratch that"**, **"never mind"** or
**"cancel that"** takes back what was said just before it — within the
utterance, or the previous paste. Dictation carries on either way.

A phrase only counts when it is set apart, the way the Return command is: what
comes before it is the start of the utterance or punctuation (how the model
writes a pause), and what follows is the end or punctuation. Run into a
sentence, it is just words.

## Esc throws away an utterance in progress

1. Start dictation with TextEdit focused.
2. Begin saying `ParagraphEn`.
3. While still speaking, press Esc.

Assert: nothing is inserted into the document.
Assert: no entry is added to **Last Transcriptions**.
Assert: the menu bar icon and the overlay both show the cancelled state in red
for about a second.
Assert: dictation returns to the ready state and stays active.
Assert: saying `HelloEn` afterwards is transcribed normally.

## Esc throws away a transcription that is running

1. Start dictation with TextEdit focused.
2. Say `SentenceEn`, pause until the transcribing state appears, and press Esc.

Assert: nothing is inserted into the document.
Assert: the cancelled state is shown.
Assert: speech that had already started again is not lost — it becomes the
next utterance.

## Esc is the app's when there is nothing to cancel

1. Start dictation and stay quiet, so the menu bar shows the ready state.
2. Press Esc in a dialog, or anywhere else Esc does something.

Assert: Esc does what it always does there.
Assert: no cancelled state is shown, and the next utterance is transcribed.
Assert: Esc with a modifier held (⌘Esc, ⌥Esc) always passes through.

## Esc during an utterance is Earshot's alone

1. In a chat app where Esc clears the message field, start dictating.
2. While speaking, press Esc.

Assert: the utterance is thrown away.
Assert: the chat app does not also act on that Esc.

## "Scratch that" within an utterance

1. Start dictation with TextEdit focused.
2. Say "Meet at three, scratch that, meet at four."

Assert: "Meet at four." is inserted, and nothing before the phrase.
Assert: **Last Transcriptions** shows "Meet at four.".
Assert: "never mind" and "cancel that" do the same, and only the last phrase in
an utterance counts.
Assert: with **Say punctuation aloud** on, "Meet at three comma scratch that
comma meet at four period" does the same: the spoken commas are the pauses
that set the phrase apart.

## "Scratch that" ending an utterance

1. Say "Meet at three. Scratch that."

Assert: nothing is inserted.
Assert: the cancelled state is shown.

## "Scratch that" on its own takes back the previous paste

1. Say `SentenceEn` and wait for it to be inserted.
2. Pause, then say "Scratch that."

Assert: the sentence inserted in step 1 is removed from the document.
Assert: the cancelled state is shown.
Assert: a second "Scratch that." removes nothing more — only the last paste can
be taken back.

## A correction replaces the previous paste

1. Say "Meet at three." and wait for it to be inserted.
2. Pause, then say "Scratch that, meet at four."

Assert: "Meet at three." is removed and "Meet at four." takes its place.

## The previous paste is only removed while it is still there

1. Say `SentenceEn` and wait for it to be inserted.
2. Type a word after it, or click somewhere else in the document.
3. Say "Scratch that."

Assert: nothing in the document changes.
Assert: the same holds after switching to another app, and after a message was
sent with the Return command.

## Ordinary speech is not a command

1. Say "Never mind the weather, let's go."
2. Say "Please cancel that order."

Assert: both are inserted as said.

## With the Return command

1. With **Press Return when you say the command** on, say "Hi, scratch that,
   hello. Send."

Assert: "Hello." is inserted and Return is pressed.
