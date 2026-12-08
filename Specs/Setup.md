# Setup

Covers the path from an unopened app to a working engine, and every later
return to it. One window titled "Earshot Setup" carries all of it: the
transcription model, the microphone, and the right to paste into other apps.

There is no separate permissions window. The transcription model does not
arrive on its own — it is downloaded because the user chose it here.

## Opens on first launch

1. Remove `~/Library/Application Support/Earshot/` and reset the app's
   microphone and accessibility grants in System Settings.
2. Open Earshot.

Assert: a window titled "Earshot Setup" appears.
Assert: it is headed **Let's get you set up**, followed by "To use Earshot,
you need to download a transcription model and grant some basic permissions."
Assert: it holds exactly three cards, in this order: **Choose a model**,
**Microphone**, and **Inserting text in your apps**.
Assert: the **Choose a model** card is expanded and is the one picked out as
wanting the user; both permission cards are collapsed to their headings.
Assert: no transcription model has been downloaded — the model card is still
waiting to be told.
Assert: the window offers **Quit**, and quitting from it closes the app.

## The card that needs attention is the one that is open

1. Start from a fresh first launch.
2. Grant the microphone permission.

Assert: the topmost unfinished card is the expanded one at any moment.
Assert: a finished card collapses to a single line carrying a checkmark and
what it settled — **Granted** for a permission, the model's name and
**Downloaded** for the transcription model.
Assert: an unfinished card can be clicked open, and an open one clicked shut,
without changing what has been granted or downloaded.
Assert: a finished card does not open when it is clicked, and carries no
chevron inviting it to be — its line already says everything the body would.
Assert: a card that was open by hand when it settled folds away with the
rest.
Assert: the window resizes to fit as cards open and close, and stays anchored
at its top-left corner.

## Chooses and downloads the preselected model

1. Start from a fresh first launch.
2. Read the **Choose a model** card.
3. Click **Download**.

Assert: the card explains that the model runs locally: "Download a model that
will be used locally on your Mac for the transcription. You can change it later
in settings."
Assert: the model control is preselected to Cohere Transcribe 2 Nano and names
its download size.
Assert: no download starts until **Download** is clicked.
Assert: the card shows a progress indicator, how much of the download has
arrived, and a control to cancel it.
Assert: the card collapses to a checkmark, the model's name and **Downloaded**
when the download finishes.
Assert: the downloaded model becomes the active model.

## Chooses a different model

1. Start from a fresh first launch.
2. Open the model control in the **Choose a model** card.

Assert: the models are grouped by engine, as in **Settings… → Transcription**,
with each group's few words on what the engine is.
Assert: every model shows its name and download size, and no row carries a raw
repository or variant identifier.
Assert: picking another model changes what **Download** will fetch and nothing
else.
Assert: the model cannot be changed once its download is running — cancelling
it first puts the choice back.
Assert: picking an English-only model narrows the default language selection to
English once it is downloaded and active, the way activating one later does —
`Specs/TranscriptionModel.md`.

## Cancels the model download

1. Start a download of Whisper Large v3 Turbo from the setup window.
2. Click the cancel control.

Assert: the download stops and the card goes back to offering the model control
and **Download**.
Assert: no partial files are left in the models directory.
Assert: no model is active, and setup stays unfinished.

## Recovers from a failed model download

1. Disconnect from the network.
2. Start a download from the setup window and wait for it to fail.
3. Reconnect and click **Try Again**.

Assert: the card states that the download failed and why.
Assert: it offers **Try Again** and **Choose Another Model**.
Assert: no partial files are left behind.
Assert: the other three cards stay usable while the model card shows the
failure.
Assert: **Try Again** completes the download.
Assert: **Choose Another Model** puts the model control back with the failed
model still selected, so a smaller one can be picked instead.

## Grants both permissions

1. Start from a fresh first launch.
2. Open the **Microphone** card and click **Grant Microphone Permission**, then
   allow the macOS dialog.
3. Open the **Inserting text in your apps** card and click **Grant Permission
   for Inserting Text**, then allow the macOS dialog.

Assert: the **Microphone** card explains "Earshot listens through your
microphone to hear what you dictate. Audio never leaves your Mac."
Assert: the **Inserting text in your apps** card explains "Transcriptions are
pasted into whatever app you're using. For this, Earshot needs the
accessibility permission."
Assert: each card collapses to a checkmark and **Granted** as it is allowed.
Assert: neither grant disturbs a download in progress, of either kind.

## Comes back to the front after a permission dialog

1. Open a browser or another app full screen behind the setup window, so the
   setup window is in front of a window that would hide it.
2. Open the **Microphone** card and click **Grant Microphone Permission**.
3. Allow the macOS dialog.

Assert: the setup window is on top once the dialog goes away — over the other
app's window, not behind it.
Assert: the same holds when the dialog is dismissed without allowing, and for
the accessibility permission.
Assert: it stays on top while the user is elsewhere, and goes back to being an
ordinary window as soon as they click it — from then on it sits among their
windows like any other.
Assert: a grant that finishes setup closes the window instead of raising it,
and leaves nothing floating over what the user went back to.
Assert: closing the window while setup is unfinished leaves nothing on top, and
**Finish Setup…** opens it as an ordinary window again.

Earshot stops being the active app for as long as the macOS dialog is up, and
when the dialog goes away macOS hands the front back to whichever app was there
before — often the browser the user was reading, not the window that asked. The
window has to claim it back itself, or the user is left looking at another app
with setup waiting unseen behind it.

Asking for it back is not enough. Since macOS 14 an app that is not the active
one cannot take the front by asking, and Earshot is an accessory app asking
from behind a system window, so the request is refused. What it can do is put
the window above the other app's windows and keep it there, which is why it
floats rather than merely raising itself.

## Comes back after a grant made in System Settings

1. Start from the setup window and click **Grant Microphone Permission**.
2. Dismiss the macOS dialog without allowing, so the button becomes **Open
   System Settings**.
3. Click it, switch the permission on, and close System Settings.

Assert: the setup window is on top as soon as the switch is thrown, over System
Settings.
Assert: closing System Settings leaves it on top, rather than under whatever was
behind System Settings.
Assert: the **Microphone** card is collapsed and ticked, and the next card is
the open one.

Both permissions arrive this way as often as not — accessibility has no dialog
to answer, only a prompt that sends the user to System Settings, and a
microphone dialog that was dismissed leaves the switch as the only way through.
A grant made there is not an answer to a question still open: the microphone is
already settled at denied, and goes from there to granted. That is an answer
too. The only change that is not is a permission being switched off — a
revocation, made in System Settings where the user still is, which nothing
should jump in front of.

## Works on all three at once

1. Start from a fresh first launch.
2. Click **Download** on the model card.
3. Without waiting for it, grant both permissions.

Assert: the download keeps running while the permission dialogs come and go.
Assert: the model card stays expanded showing its progress, and the microphone
card opens beneath it rather than waiting for it.
Assert: the window closes on its own when the last of the three completes,
whichever it is.
Assert: the engine starts only once all three hold.

## Dismisses a macOS permission dialog

1. Start from the setup window with neither permission granted.
2. Click **Grant Microphone Permission**.
3. Dismiss the macOS dialog without allowing.

Assert: the button changes to **Open System Settings**.
Assert: clicking it opens System Settings at Privacy & Security.
Assert: the explanation in the card is unchanged.
Assert: granting the permission in System Settings updates the window within
about a second, without restarting the app.

## Closes the setup window before finishing

1. Start from the setup window with something still outstanding.
2. Close the window.
3. Click the menu bar icon.

Assert: the menu shows **Finish Setup…** in place of **Start Listening**.
Assert: choosing **Finish Setup…** reopens the window with the same cards
finished and unfinished as before.
Assert: a permission granted in System Settings while the window is closed is
picked up the next time the menu bar menu is opened.
Assert: a download running when the window was closed keeps running, and the
reopened window shows its progress.

## Skips setup when everything is in place

1. Quit Earshot after a completed setup.
2. Open it again.

Assert: no setup window appears.
Assert: nothing is re-downloaded.
Assert: the menu bar menu offers **Start Listening**.

## Opens again when a permission is revoked

1. Complete setup, then revoke Earshot's accessibility access in System
   Settings.
2. Open Earshot, or open the menu bar menu if it is already running.

Assert: the setup window opens, headed the same as on first launch.
Assert: the model and microphone cards are collapsed with checkmarks; the
accessibility card is the expanded one.
Assert: macOS does not show its own dialog for a permission it has already been
asked about, so the card offers **Open System Settings**.
Assert: the window closes on its own once the permission is restored, and
dictation becomes available again.

## Opens again when no model is downloaded

1. Quit Earshot after a completed setup.
2. Delete every downloaded transcription model from
   `~/Library/Application Support/Earshot/`.
3. Open Earshot.

Assert: the setup window opens with both permissions collapsed and ticked.
Assert: the model card is the expanded one, preselected to the model that was
active before, not to the default, Cohere Transcribe 2 Nano.
Assert: the model is not re-downloaded until **Download** is clicked.
Assert: dictation becomes available once the download finishes, and not before.

## Opens again when the active model's files are gone

1. Quit Earshot with Whisper Small active and Whisper Base also downloaded.
2. Delete Whisper Small's files from
   `~/Library/Application Support/Earshot/`.
3. Open Earshot.

Assert: the setup window opens with the model card expanded and Whisper Small
selected.
Assert: Earshot does not quietly fall back to Whisper Base, and does not
re-download Whisper Small without being asked.
Assert: choosing Whisper Base in the card and clicking **Download** is allowed,
and makes Whisper Base the active model without downloading it again — it is
already on disk.
Assert: models other than the active one are not checked for missing files.

## Starts listening on launch by default

1. Open Earshot with setup already complete and **Start listening on launch**
   on.
2. Wait for the engine to finish loading.

Assert: dictation activates without any click.
Assert: the menu bar icon shows the active state.
Assert: the menu bar menu offers **Stop Listening**.
