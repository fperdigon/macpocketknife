# Local builds

Launch local builds only via scripts/run-local.sh so they match the released app.

## Testing in a macOS VM

Test in a disposable clone of the CI golden image `runner-base`, never in a base VM.

1. `utmctl clone runner-base --name macpocketknife-<pr>-test` (`runner-base` must be stopped).
2. `utmctl start` the clone (without `--hide` when you need screenshots).
3. When done, `utmctl stop` and `utmctl delete` the clone.

- Never start or modify `runner-base`, `rmount-test-base` or `macos-test-rmount26` for testing.
- Never name a clone `runner-job-*`: the CI orchestrator deletes those.
- At most two macOS VMs can run at once, and CI jobs need one of them.
- The clone uses Host Only networking (the host is `192.168.160.1`). Bind test servers to that address only.
- The clone is not a clean Mac (Xcode, CI keychain, SIP disabled, extra permissions). A Gatekeeper
  first-launch or permission-prompt test needs a clean VM and the maintainer's OK.
- Never put secrets or signing material in a clone.
- Changing `runner-base` itself is maintenance, not testing: follow the "Golden image" rules in the
  self-hosted runner onboarding notes and leave it clean and stopped.
