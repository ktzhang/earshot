# Dictionary

The user's own words, applied to every transcription before it is pasted —
whichever model wrote it. An entry is **When I say → Write**: a phrase, and
what to write when it is heard.

## A spelling fixes how a word is written

1. Open **Settings… → Dictionary**, choose **Add Word**, and enter "Kevin Zhang"
   with **Write** left blank.
2. Say "I talked to kevin zhang."

Assert: "I talked to Kevin Zhang." is pasted — the phrase exactly as typed,
capitals and all.
Assert: the same letters spaced or hyphenated differently ("kevin-zhang",
"kevinzhang") are written the same way.
Assert: a phrase is never matched across other punctuation: "kevin. Zhang"
stays as it is.
Assert: a word that only contains the phrase is left alone: "kevinson" is not
"Kevin" + "son".

## A replacement writes something else

1. Add "btw" with **Write** "by the way".
2. Say "I'm late, btw."

Assert: "I'm late, by the way." is pasted, whatever case the model gave "btw".
Assert: opening a sentence, the replacement opens it with a capital — "Btw, it
works." becomes "By the way, it works." — unless it opens with something that
is not a plain word, such as an email address, which is written as typed.
Assert: a long **Write** works the same way, as a snippet: "my email address"
can write the address itself.

## Matching rules

Assert: when two entries could match at the same place, the longer one wins.
Assert: what an entry writes is never matched again by another.
Assert: entries with an empty phrase do nothing.

## Works with the send command

1. Turn on **Press Return when you say the command**, and add "my email
   address" → an address.
2. Say "My email address. Send."

Assert: the address is pasted and Return pressed — the dictionary runs first,
and the command is found at the end of what it wrote.

## Import from Wispr Flow

1. With Wispr Flow installed, open **Settings… → Dictionary** and choose
   **Import from Wispr Flow**.

Assert: every entry in Wispr Flow's dictionary that is not deleted is added,
spellings and replacements alike, its snippets included.
Assert: a phrase Earshot's dictionary already has, in any case, is not added
again; importing twice adds nothing the second time.
Assert: the pane says how many were added, or that there was nothing new.
Assert: Wispr Flow's database is only read — never written or locked — so the
import is safe while Wispr Flow is running.
Assert: the button is offered only when Wispr Flow's database is there.
