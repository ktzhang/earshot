# Mute While Talking

What **Mute sound while you talk** does to every other app's sound, and when
it lets it back.

Other apps are silenced through a Core Audio process tap rather than through
the output device's own mute or volume. Many devices have neither — a USB DAC
with a fixed output, for one — and a tap leaves the user's own volume and mute
exactly as they were.

## Off on a fresh install

1. Install Earshot fresh and open **Settings… → Dictation**.

Assert: **Mute sound while you talk** is in **Settings… → Dictation**, under a
**While You Talk** heading, and is off.
Assert: with it off, nothing Earshot does changes what other apps play.

## Turning it on asks for permission there and then

1. Open **Settings… → Dictation** and turn on **Mute sound while you talk**.

Assert: macOS asks for **System Audio Recording** permission the first time,
while the setting is being turned on — never in the middle of a sentence,
where the dialog would take the focus the transcription was about to be pasted
into.
Assert: other apps' sound is back as soon as the dialog is answered.
Assert: refusing it leaves the setting on but inert: nothing is silenced, and
dictation is otherwise unchanged.

## Silences other apps while you talk

1. Turn on **Mute sound while you talk** and grant the permission.
2. Play music in another app.
3. Say SentenceEn.

Assert: the music goes silent when the speech starts.
Assert: it stays silent while the batch is transcribed.
Assert: it plays again once the text is pasted.
Assert: the Mac's own volume and mute are never changed — the menu bar's volume
control reads the same throughout.

## Every way out of an utterance lets the sound back

1. Start talking with the setting on, then end the utterance by saying the
   cancel word, by clicking **Stop Listening**, or with a failure.

Assert: other apps play again in each case.

## Turning it off mid-utterance

1. Start talking with the setting on.
2. Turn **Mute sound while you talk** off before the text is pasted.

Assert: other apps play again at once.

## Quitting or crashing never leaves the Mac silent

1. Start talking with the setting on.
2. Quit Earshot — or force-quit it.

Assert: other apps play again. The tap belongs to Earshot's process and goes
away with it.

## Speakers

On speakers rather than headphones, the microphone can hear what other apps
play. Loud enough, it starts a batch as speech would, and that batch silences
the music. This is a known limit until speech is told apart from other sound;
the setting's explanation says so.
