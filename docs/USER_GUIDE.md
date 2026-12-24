# MacPocketKnife user guide

MacPocketKnife is a personal pocket multi-tool for the Mac menu bar. Its first
tool is a battery guard for forgotten `caffeinate` processes and the app’s own keep-awake.

## Availability and installation

The app monitors battery power and sleep blockers from the menu bar. It provides
battery status, Keep awake, Settings, local notifications, optional Telegram
alerts, and in-app updates. Console-started `caffeinate` processes are terminated
immediately; app-started `caffeinate` is reported and handled at the configured
kill threshold.

## Install

Install with Homebrew or manually from a DMG; follow the corresponding steps in
[README.md](../README.md#install) without repeating them here. The app requires
macOS 13 or later on Apple silicon or Intel. Builds are ad-hoc signed and not
notarized.

Source builds require macOS 13 or later and Swift 6:

```sh
swift build
swift test
swift run MacPocketKnife
```

Use the menu bar menu's Quit command to exit.

## Keep-awake toggle

Turn on Keep Awake in the menu bar to prevent idle system sleep. Turn it off to
release the app's assertion. Indefinite operation is the default. Settings lets
you choose a default duration, and the app restores saved Keep awake state on launch.

## Keep unlocked

Turn on **Keep unlocked**, directly below Keep awake in the menu, to keep the
display awake and prevent the idle screen saver, display sleep and inactivity
lock. Its checkmark shows when it is active. Turn it off to release its own
assertion. It also prevents idle system sleep and works independently of Keep awake.

The Mac stays unlocked and un-dimmed while this is on, so only use it where you
trust the surroundings. Manual lock (Ctrl-Cmd-Q), closing the lid and MDM or other
password policies still apply; this feature does not bypass them.

Keep unlocked uses the same default duration setting as Keep awake (indefinite
by default). Its state and expiry are saved separately and restored on launch.
On battery, it receives the same escalating alerts, mentioning that the display
is kept awake, and is released at the battery kill threshold.

## Dictation

Choose **Dictate** below **Keep unlocked**, or press **Control-Option-Command-T**,
to start recording from the default microphone and transcribing live. A red dot
appears beside the menu bar icon while recording. Choose **Stop dictation** or
press the shortcut again to stop and copy the transcript. Paste with **Command-V**.
A local notification confirms the copy with a word count. Empty dictation leaves
the clipboard unchanged and shows “No speech detected”. Recording stops and copies
automatically after ten minutes. Audio or recognition errors discard the session.
Toggling again while permission requests are pending cancels startup.

In **Settings > Tools > Dictation**, enable or disable the global shortcut and
choose its letter (A–Z). Control, Option and Command are fixed modifiers. A shortcut
conflict is shown in settings and a local notice; choose another letter. Shortcuts
use the physical ANSI letter-key positions and require no Accessibility permission.

**Dictation language** defaults to the current system locale. The language picker
also lists locales supported by Apple's on-device speech recognizer. All app labels
remain in English. Enable offline dictation for the chosen language in **System
Settings > Keyboard > Dictation**, allowing any language download to finish. If
on-device recognition is unavailable, the app stays idle and explains this step;
it never falls back to server recognition.

The first use requests **Microphone** and **Speech Recognition** permissions.
If denied, allow MacPocketKnife under **System Settings > Privacy & Security >
Microphone / Speech Recognition**, then retry. Microphone permission controls are
available in **Record screen… > Permissions** and **Settings > Tools**. A working default audio input is
required; change it under **System Settings > Sound** if needed.

Apple's Speech framework processes speech on device. MacPocketKnife does not save
or log audio or transcripts, and sends no dictation data anywhere. Recognition uses
memory only during the session. Only the final text goes to the general clipboard;
notifications contain only a word count. Clipboard managers and Universal Clipboard
may retain or sync that text outside the app. Replace or clear your clipboard when
finished if the text is sensitive.

## Audio recording

Choose **Record audio…** directly below **Record screen…**. In the small options
window, select **Microphone**, **System audio**, or both, then press **Start
recording**. Both toggles default on and persist between sessions. At least one
source must be enabled. There is no global audio recording shortcut.

Microphone capture requires macOS 15 or later and an available input device.
On macOS 13/14, enable **System audio**; microphone capture is unavailable.
If the microphone is denied or cannot start, a recording with system audio
continues and the saved notice explains the fallback. A microphone-only attempt
fails if the microphone is unavailable, rather than saving a silent session.

The **Permissions** section reuses the microphone authorization controls. A button
appears only while microphone permission is missing. ScreenCaptureKit needs Screen
Recording permission, including for its microphone-only stream, but macOS cannot
reliably report that status in advance. The window shows a neutral explanation;
**Open Screen Recording settings** appears only after a start attempt reports a
denial. Allow access in **System Settings > Privacy & Security > Screen & System
Audio Recording** (called **Screen Recording** on older macOS), then retry. A
relaunch may be necessary. The options window takes no screenshots.

While recording, the menu item becomes **Stop audio recording** and the menu bar
shows a red recording indicator with elapsed time. Stop to finalize one AAC file
with one mixed audio track: 48 kHz stereo at approximately 128 kbps. No video track
is saved. Microphone and system audio are mixed locally from memory-only PCM
buffers; the app excludes its own system audio.

Files are named `Audio YYYY-MM-DD HH.MM.SS.m4a`, with a numbered suffix for
collisions, in the same folder selected in **Settings > Tools > Screen recording**.
The default is `~/Movies/MacPocketKnife`. **Show recordings and screenshots in Finder** opens that
folder for audio, video and screenshots. The **Audio recording saved** notification includes
**Show in Finder** to select the saved file. Temporary `.Recording-<uuid>.m4a`
files are renamed atomically after finalization. At least 1 GB of free space is
required to start, and critically low space stops and finalizes capture.

Only one audio or screen recording can run at a time, including startup and
finalization. A second start shows a notice asking you to stop the current one.
Quitting or installing an update stops and finalizes audio as it does video.
Audio recording does not keep the Mac awake. System sharing controls, sleep,
device changes, or capture errors may end a session early.

## Screen recording

Choose **Record screen…** below **Dictate** to open the **Screen Recording**
window. Screen cards show live screenshot previews, display names, pixel resolutions,
and a **Main** label. In **One screen** mode, click a card: an accent border and
checkmark identify the selected screen, and the others are dimmed. In **All screens
(separate videos)** mode, every card is highlighted and labeled **Video 1**,
**Video 2**, and so on. This mode is hidden when only one display is connected.
Scroll horizontally to see more screens. Previews refresh about every second while
the window is visible and stay in memory only; they are never saved or sent.
They need the same Screen Recording permission as recording, and opening the
window may prompt for it. If previews fail, polling stops and placeholders remain.
Click **Allow screen preview** to request access and open **System Settings >
Privacy & Security > Screen Recording**. Previews retry when you return to the
window or after a few seconds. macOS may ask again after an app update.

The recording window always shows a **Permissions** section with **Screen
Recording** and **Microphone** rows. Successful previews show a check mark and
**Allowed** for Screen Recording, with no permission button. While previews are
loading or access has not been checked, the status is neutral. If previews fail,
**Open Screen Recording settings** opens the screen capture permission pane;
**Allow screen preview** still requests access and retries previews.
The Microphone row shows a check mark and **Allowed** with no button when access
is granted. Choose **Allow microphone** when it has not been requested, or
**Open Microphone settings** when access is denied or restricted. The Settings >
Tools microphone button also disappears once authorized. Status refreshes when
the window appears, the app becomes active, the window becomes key, and preview
polling changes. Permission controls do not appear in the menu bar drop-down.

After an update, the app resets its old permission entries automatically when
**Reset permissions after updates** is enabled in **Settings > General**.
Re-allow access in **Record screen… > Permissions**. If microphone access still
fails, quit MacPocketKnife and run
`tccutil reset Microphone io.github.fperdigon.macpocketknife` in Terminal. Reopen
the app, choose **Allow microphone** in the recording window, and allow access
in the macOS prompt.

Set **Include microphone**,
**Show cursor**, and **Frame rate** (30 or 60 fps), then press **Start recording**.
All-screens mode creates one video per screen. On macOS 14+, **Choose with system
picker…** dims the cards and opens the system picker after you press Start;
cancelling the picker starts nothing. **Cancel** or closing the options window
starts nothing. Opening it again brings the existing window to the front.

Changes are saved as you make them and stay in sync with **Settings > Tools >
Screen recording**, which still holds the same options. Press
**Control-Option-Command-R** to start immediately with the saved options, without
opening the options window. A saved **Choose with preview…** choice opens the
preview picker instead.

Recordings include your selected display and system audio: videos, calls, and
other apps' sound. The app's own audio is excluded. A red **⏺ mm:ss** indicator
shows elapsed time; it appears alongside the Dictation dot when both tools are
active. Choose **Stop recording** or press the shortcut again to finalize the
file. A local **Screen recording saved** notification includes the file name
and folder path.

Displays are remembered by stable UUID. If a saved display is disconnected,
the options window and Settings show **(not connected)** and explain that the
main display is used; reconnecting restores the saved choice. On macOS 13,
a previously saved preview choice uses the main display. If one screen stops
sharing or is unplugged, the other recordings continue; the final notification
mentions the interrupted display.

Files go to **~/Movies/MacPocketKnife** by default. The folder is created when
needed. Names use local time: **Screen yyyy-MM-dd HH.mm.ss.mp4**, with a numbered
suffix when necessary to avoid overwriting recordings. Recording multiple displays
adds ` - <display name>` before the suffix and extension. Names are sanitized
and duplicate display names receive distinct numbered filenames. **Show recordings in
Finder** opens the folder. Edit or trim recordings with **QuickTime Player**.

In **Settings > Tools > Screen recording**, enable or disable the global shortcut,
choose its A–Z key, select 30 or 60 fps, show or hide the cursor, and choose or
reset the save folder. Control, Option and Command are fixed modifiers. Choose a
key different from Dictation's key; duplicate shortcuts are refused and explained
in settings. Carbon shortcuts use physical ANSI key positions and need no
Accessibility access. **Include microphone (mixed into the same audio track)** defaults to on.
On macOS 15+, your microphone and system audio are mixed into one 48 kHz stereo
AAC track so players hear both. Turn it off in **Settings > Tools > Screen recording >
Include microphone**. If microphone access is denied or
the device cannot start, video and system audio still record; the
saved notification explains the fallback. Allow access in **System Settings >
Privacy & Security > Microphone** to include your voice. The recording window's
**Permissions > Microphone** row is always visible, and **Open Microphone
settings** remains available next to the toggle in **Settings > Tools** when
access is denied or restricted. macOS may
reset microphone permission after an app update; the status refreshes when you
return to the app. On older macOS versions,
recording continues without the microphone and shows the macOS 15 requirement
once per app session.

On first use, approve the macOS **Screen Recording** prompt. In **System Settings >
Privacy & Security > Screen & System Audio Recording**, enable MacPocketKnife
(the pane may be called **Screen Recording** on older macOS versions). You may
need to quit and relaunch the app after granting access, then start recording
again. Open **Record screen… > Permissions** to check access and open the
matching System Settings pane when permission is needed.
Starting a recording requests microphone access only if **Include microphone**
is enabled; you can also request it explicitly with **Allow microphone** in the
recording window.
macOS may show a consent dialog for direct screen and audio access the first time
you record (and periodically); it can appear in that recording.

Capture uses native display pixels, H.264 video, and 48 kHz stereo AAC system
audio. Each selected display gets its own video; protected content may be blank or
silent, and high resolutions or 60 fps can exceed the Mac's encoder capacity.
Slow storage may cause dropped frames. At least 1 GB of free space is required
to start; recording stops and finalizes if space becomes critically low or
capture fails. Empty or unusable files are removed. Stopping sharing from macOS,
disconnecting the display, or quitting the app also finalizes the recording.
There is no duration limit. Recording does not keep the Mac awake: sleep,
locking, and lid behavior still apply. All capture and encoding stay on the Mac;
recording content is never logged or sent to Telegram.

## Screenshot to clipboard

Choose **Screenshot to clipboard…** in the menu bar. The pointer turns into the
native crosshair: drag to select an area, press Space to switch to window mode,
or press Esc to cancel. The image goes straight to the clipboard, so paste it
with Command-V into WhatsApp, Messages, Slack or any other app. A copy is
also saved as a PNG named `Screenshot YYYY-MM-DD at HH.MM.SS.png` (`-2`, `-3` for
collisions) in the recordings folder (default `~/Movies/MacPocketKnife`, changeable in
**Settings > Tools > Screen recording**). If the file cannot be saved the clipboard
copy still works and the notice says so. Files are readable only by you; the app never
deletes them, so remove them in Finder (**Show recordings and screenshots in Finder**)
when you no longer need them. Hover over **Screenshot to clipboard…**, **Record screen…**
or **Record audio…** to see the folder (with your home folder shown as `~`). The menu item is disabled while a selection is in progress, and
it works while a screen or audio recording is running.

It needs the same Screen Recording permission as the recorder. If the capture
fails, the app offers a shortcut to the Screen Recording privacy pane.

## External sleep blockers

The app applies these rules:

- Console-started `caffeinate`: terminate it immediately, notify you, and let the
  app take over keep-awake control. Classification requires conservative console
  ancestry evidence; incomplete or unknown ancestry is treated as app-originated.
- `caffeinate` started by another app, or not classifiable: report it, then
  terminate it only at the battery kill threshold while on battery power.
- Other sleep blockers, such as media players: ignored by default. Enable “Also list other apps that keep the Mac awake (information only)” in Protection settings to list them in the menu. They never trigger notices, battery alerts, or termination.

Only current-user processes are eligible for termination. The default retry
limit is three termination actions per process name in a rolling 60-second
window, preventing a loop if a process repeatedly relaunches.

## Battery alerts and kill threshold

While on battery with `caffeinate`, Keep awake or Keep unlocked active, the core schedules an initial
alert, immediate escalation when severity increases, and repeated alerts:

| Battery level | Default repeat interval | Severity |
|---|---|---|
| 50% or higher | 10 minutes | Normal |
| Below 50%, at least 20% | 2 minutes | Urgent |
| Below 20% | 1 minute | Critical |

Alerts stop when external power returns or the blocker disappears. The core
also stops scheduling when the battery percentage is unknown.

At or below the default **15% kill threshold**, while on battery, eligible
`caffeinate` processes are terminated and the app releases both of its own assertions.
Other sleep blockers are ignored except for the optional informational menu listing. Settings controls the threshold and
alert levels and intervals. Alerts are delivered through local notifications;
macOS notification authorization must be allowed for them to appear.

## Telegram setup

Telegram alert delivery is optional and configured in Settings. The bot token is
stored in the macOS Keychain.
The intended setup is:

1. Open Settings and enable Telegram delivery.
2. Use an existing bot token, or open Telegram's BotFather and use `/newbot` to
   create a bot. Follow its prompts and keep the resulting token private.
3. Enter the token in Settings and validate the bot.
   Tokens must be stored only in the macOS Keychain.
4. Begin chat discovery, then open a private conversation with the bot and send
   exactly `/start`. Send a new message after discovery begins: the core discards
   the existing backlog. Discovery times out after 60 seconds by default; retry
   and send a fresh `/start` if needed.
5. Choose Send test message and verify receipt before enabling
   routine delivery. The existing core test-message operation is not silent.

**Silent mode:** routine alerts can be sent without sound;
the core channel supports this option. Telegram alerts are intended to respect
the phone's silent and Do Not Disturb settings. Urgency uses frequency and wording;
delivery and sound also depend on Telegram and device settings.

## Updates

Choose **Check for Updates…** in the status menu, or open **Settings > Updates**
and choose **Check now**. Stable releases are the default; select Nightly for
the newest published development build. A development build with no known commit
never reports that it is current on the Nightly channel.

Automatic checking is on by default. It runs at launch at most once every
24 hours, including failed checks; disable it in Settings for manual checks.
**Later** dismisses an offer. **Skip this version** suppresses that release in
background checks; a manual check can still offer it. Changing channels clears
the skipped release.

**Install and relaunch** downloads the DMG over HTTPS from github.com with
progress, requires a SHA-256 digest (GitHub's, or the release's `.sha256` file;
without one the install is refused), mounts the image read-only, and checks that
the app is not a symbolic link, has the right bundle identifier, matches the
offered release's version and channel, is not a downgrade (stable), and has a
self-consistent ad-hoc code signature. These checks do not prove who published the
update: anyone controlling the project's GitHub releases could publish one. A
signed-update scheme is planned. Installation stages the bundle on
the same volume and atomically replaces it, retaining a backup through validation.
If installation fails, the app reports an error and restores the backup when
replacement has started. The destination folder must be writable.

The app saves and flushes its current Keep awake and Keep unlocked states before quitting. A helper
waits for exit and reopens the installed app, which restores the saved state and
expiry. Checks use GitHub's public API; installation downloads only the chosen
release asset. There is no telemetry. See [PRIVACY.md](PRIVACY.md).

## Diagnostic logs

Open **Settings > About > Logs > Open logs folder** to reveal daily logs in
Finder. They are stored at `~/Library/Logs/MacPocketKnife` and kept for 30 local
calendar days. They stay on this Mac and are never uploaded automatically.
Logs record state changes, durations, counts, and error categories; dictation,
recording content, Telegram message bodies, and credentials are excluded.

For a bug report, reproduce the problem, open the relevant day's `.log` file,
and check the complete file for private information before sharing it. Remove
anything you do not want to disclose, then attach that checked copy to your
report along with reproduction steps and the app version. You can also inspect
entries in Console.app using subsystem `io.github.fperdigon.macpocketknife`.

## Privacy and removal

There is no telemetry. Local operation needs no network. Optional Telegram
delivery shares the bot credential, destination chat ID, and message content
with Telegram. Machine-name inclusion is opt-in and off by default. Keep tokens
and chat IDs out of logs and shared diagnostics. See [PRIVACY.md](PRIVACY.md).

To remove everything:

1. Disable Telegram and Keep Awake if desired, then quit the app and remove the
   installed app or local build products.
2. If setup or core use stored a token, delete the generic-password Keychain item
   with service `macpocketknife` and account `telegramBotToken` in Keychain
   Access. If a custom service was used, remove its corresponding item instead.
3. Remove the app's UserDefaults preferences using the installed app's actual
   preferences domain. Uninstalling alone does not delete preferences or tokens.
4. Revoke the token through BotFather if it should no longer work. Remove the bot
   and Telegram conversation separately if desired; deleting local data does not
   erase messages already delivered to Telegram.

## Permissions after updates

Ad-hoc signed updates can invalidate macOS permission grants. **Settings > General >
Reset permissions after updates** is on by default. On the first launch, and whenever
the main executable's SHA-256 changes (including nightlies with the same version),
the app uses the system `/usr/bin/tccutil` tool to reset only its own
`io.github.fperdigon.macpocketknife` entries for Microphone, ScreenCapture, and
SpeechRecognition. It never resets another app's entries or all apps' permissions.
Re-allow Screen Recording and Microphone in **Record screen… > Permissions**;
dictation requests Speech Recognition again on use. A local notice appears if
notifications are authorized and at least one reset succeeds. Turn the setting off
to keep existing entries. Resets do not grant access or read capture content.
