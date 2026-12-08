# Submit Command

With **Press Return when you say the command** turned on — it is off until
the user turns it on — saying the command phrase, **send** unless they choose
another, at the end of what they dictate pastes the rest and then presses
Return, which is how a chat app sends a message. Nothing else Earshot does ever
presses Return.

The phrase only counts when it fits as a command: it is the last thing said,
and it stands apart from what comes before it — said on its own, or after a
pause, which the model writes as punctuation. Run into a sentence, it is just a
word.

## Pastes the rest, then presses Return

1. In a chat app's message field, with the setting on, say "Review this PR",
   pause briefly, and say "send".

Assert: "Review this PR." is pasted — without the phrase — and Return is
pressed a moment later, sending it.
Assert: the menu's **Last Transcriptions** shows "Review this PR.", not the
command.

## On its own, it only presses Return

1. Type a message, then say "send" on its own.

Assert: nothing is pasted, and Return is pressed at once.

## Run into a sentence, it is just a word

1. Say "ready to send" without a pause before "send".

Assert: "Ready to send." is pasted, and Return is not pressed.
Assert: the same holds anywhere but the end: "send it to me tomorrow" presses
nothing.

## A comma is not left dangling

1. Say "Review this PR", a short pause, "send", transcribed as
   "Review this PR, send."

Assert: "Review this PR" is pasted, without the comma.
Assert: a full stop, question mark or exclamation mark before the phrase
stays: it ends the user's own sentence.

## The phrase is the user's

1. Open **Settings… → Dictation** and set the command to "enter".
2. Say "Ship it. Enter."

Assert: "Ship it." is pasted and Return pressed.
Assert: the phrase can be several words ("press enter"), and is matched
without regard to case or punctuation.
Assert: an empty phrase, or the setting turned off, pastes everything as
said and never presses Return.
