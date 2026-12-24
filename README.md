# MacPocketKnife

A personal pocket multi-tool for the Mac menu bar. Its first tool is a battery
guard for forgotten `caffeinate` processes and the app’s own keep-awake, designed
for offline use with local alerts and an optional Telegram channel.

## Status

The app runs in the menu bar and monitors battery power and sleep blockers. It
Keep unlocked keeps the display awake for long jobs and debugger sessions.
It shows battery time remaining and watts, and provides a Keep awake toggle. A
`caffeinate` process started from a console is terminated immediately; app-started `caffeinate` is reported and handled at the configured kill threshold.
Battery alerts escalate by severity and can be delivered through macOS local
notifications or optional Telegram. Settings are available in tabs, and updates
can be checked and installed in the app.

- **Audio recording:** **Record audio…** saves microphone and/or system audio to one mixed AAC `.m4a` file (48 kHz stereo, 128 kbps) in the recordings folder. Both sources default on and are remembered. Microphone capture requires macOS 15+; system audio works on macOS 13+. Stop from the menu bar, then use **Show in Finder** in the saved notification. Audio and screen recordings cannot run together.
- **Screenshot to clipboard:** **Screenshot to clipboard…** starts the native selection (Space switches to a window, Esc cancels) and copies the image to the clipboard so you can paste it into WhatsApp, Messages or Slack. It is also saved as a PNG in the recordings folder (default `~/Movies/MacPocketKnife`), and hovering the menu items shows where files go. **Show recordings and screenshots in Finder** opens that folder. Needs the same Screen Recording permission as the recorder.
- **Screen recording:** **Record screen…** opens an options window with screen cards showing screenshot previews refreshed about every second while the window is visible, display names, and resolutions. Previews stay in memory only and require the same Screen Recording permission as recording; use **Allow screen preview** if access is needed. macOS may ask again after an app update. Choose one highlighted screen or highlight all screens for separate videos, then set microphone, cursor, and frame rate before pressing **Start recording**. Record all screens as separate MP4 videos with system audio; Control-Option-Command-R starts immediately with saved options. The same options remain in **Settings > Tools > Screen recording**. Live preview picker on macOS 14+, microphone included by default on macOS 15+ and mixed with system audio into one track, with local files and notifications. Files use `Screen yyyy-MM-dd HH.mm.ss.mp4`, adding the display name for multiple videos.
  If microphone access is denied or unavailable, video and system audio still record with a notice. Turn it off in **Settings > Tools > Screen recording > Include microphone**.
- **Dictation:** on-device voice-to-text from the default microphone, toggled from the menu or Control-Option-Command-T, with the transcript copied to the clipboard.

## Protection rules

The app applies these protection rules:

| Origin | Behavior |
|---|---|
| Started from a console (shell, Terminal, iTerm, tmux or ssh in the parent chain) | Terminated immediately; the user is told. The app takes over. |
| Started by another app, or not classifiable | Only reported. Terminated when the battery reaches the kill threshold (default 15%) on battery power. |
| The app's own assertion | Indefinite by default. Released at the kill threshold like the others. |
| Other sleep blockers (media players, other keep-awake tools) | Ignored by default (can be listed in the menu, information only) |

Only processes owned by the current user are eligible for termination. A retry
limit prevents repeated termination if something keeps relaunching `caffeinate`.
Console classification uses conservative ancestry heuristics; incomplete evidence
is treated as app-originated.

## Install

### Homebrew (recommended)

Install:

```bash
brew install --cask fperdigon/tap/macpocketknife
```

The cask removes the quarantine flag so Gatekeeper does not block this
non-notarized app (self-signed or ad-hoc).

Upgrade:

```bash
brew upgrade --cask macpocketknife
```

For Homebrew installs, use `brew upgrade` to keep Homebrew's recorded version
current; the app's own updater can make that version stale. Automatic update
checks can be turned off in **Settings > Updates**.

Uninstall:

```bash
brew uninstall --cask macpocketknife
```

Add `--zap` to remove preferences and caches:

```bash
brew uninstall --cask macpocketknife --zap
```

### Manual install (DMG)

1. Download `MacPocketKnife-<version>.dmg` and its matching `.sha256` file from
   [GitHub Releases](https://github.com/fperdigon/macpocketknife/releases).
   The latest stable release is at the top; nightlies are pre-releases.
2. In the download folder, verify the DMG with:

   ```bash
   shasum -a 256 -c MacPocketKnife-<version>.dmg.sha256
   ```

3. Open the DMG, drag **MacPocketKnife** to Applications, then eject the DMG.
4. The app is signed with a self-signed certificate (or ad-hoc) and **not notarized**, so macOS blocks it on first
   launch. Try to open it once, then go to **System Settings > Privacy & Security**,
   scroll to the message about MacPocketKnife, click **Open Anyway**, and confirm.
   On macOS 15 and later, the old right-click > Open shortcut no longer bypasses
   this block. Alternatively, if you are comfortable with Terminal, run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/MacPocketKnife.app
   ```

   This removes the download-quarantine flag from this app only.
5. A menu bar icon appears. Allow notifications when macOS asks. Open the menu
   to see status, toggle Keep awake, open Settings, or Check for Updates.

### Updating

Use **Check for Updates…** in the menu or check in **Settings > Updates**. Stable
releases are selected by default; nightly updates are optional in Settings >
Updates. Installing an update quits and reopens the app.

### Uninstall

Quit the app and delete it from Applications. To remove preferences, run
`defaults delete io.github.fperdigon.macpocketknife`. If you saved a Telegram
token, delete the Keychain item for service `macpocketknife`.

### Requirements

macOS 13 or later; Apple silicon or Intel.

## Build, test, and run from source

Requires macOS 13 or later and a Swift 6 toolchain. There are no external package
dependencies. From the repository root:

```sh
swift build
swift test
scripts/run-local.sh
```

The app runs in the menu bar without a Dock icon. Use its menu to quit.
See [CONTRIBUTING.md](CONTRIBUTING.md) for repository checks and testing guidance,
and the [user guide](docs/USER_GUIDE.md) for controls and setup.

## Privacy

No telemetry, analytics, advertising, or remote crash reporting. The optional
Telegram channel is the only intended network use. Its bot token belongs in the
macOS Keychain; nonsecret preferences stay local. Machine-name inclusion is
opt-in and disabled by default in the core formatter.

Daily diagnostic logs stay on this Mac for 30 days; open them in **Settings > About > Logs**.

The in-app updater downloads over HTTPS from GitHub, requires a SHA-256 digest,
and runs structural and code-signature consistency checks. When the running app
is signed by a certificate, the update must carry the same signer. It does not
authenticate the publisher beyond control of the GitHub account and releases (the
signer check only compares against the running app); a notarized signed-update scheme is planned (details in [privacy](docs/PRIVACY.md)).

See [privacy and removal details](docs/PRIVACY.md). Report vulnerabilities using
the private process in [SECURITY.md](SECURITY.md).

## License

Apache-2.0. Copyright 2026 Francisco Perdigon Romero and contributors.
See [LICENSE](LICENSE) and [NOTICE](NOTICE).

## Permissions after updates

Ad-hoc signed updates invalidate macOS permission grants, because the signature changes
with every build. Releases are signed with one stable self-signed certificate instead
(see below), so grants are meant to survive updates between builds signed with it. The
first update to a build signed this way, and any later certificate rotation, still needs
a one-time re-grant. **Settings > General >
Reset permissions after updates** is on by default. On the first launch, and whenever
the main executable's SHA-256 changes (including nightlies with the same version),
the app uses the system `/usr/bin/tccutil` tool to reset only its own
`io.github.fperdigon.macpocketknife` entries for Microphone, ScreenCapture, and
SpeechRecognition. It never resets another app's entries or all apps' permissions.
Re-allow Screen Recording and Microphone in **Record screen… > Permissions**;
dictation requests Speech Recognition again on use. A local notice appears if
notifications are authorized and at least one reset succeeds. Turn the setting off
to keep existing entries. Resets do not grant access or read capture content.

When the previous and the current build are signed by the same certificate, the
reset is skipped, so existing grants are kept. The app remembers the signer of the
last build it saw for this comparison.

### Stable signing identity

Release builds are signed with one self-signed certificate named
"MacPocketKnife Signing", so the signing identity stays the same from build to
build. The private key lives only in the project's CI secrets; it is not in the
repository. This is **not notarization and not an Apple Developer ID**: the
certificate is not trusted by Gatekeeper, so the first-launch warning above still
applies. Its only purpose is a stable identity, which lets macOS keep Screen
Recording, Microphone and Speech Recognition grants (and Keychain items) across
updates instead of asking again.

The first release signed this way replaces ad-hoc builds, so macOS asks for
permissions once more. If the certificate is ever rotated, expect one more re-grant.
Builds from forks or without the signing secrets fall back to an ad-hoc signature.
Details and gotchas: [signing guide](docs/SIGNING.md).

## About the author

Created by Francisco Perdigon Romero (https://github.com/fperdigon), founder of Core AI (https://core-ai.net), a company specializing in privacy-focused enterprise AI solutions.
