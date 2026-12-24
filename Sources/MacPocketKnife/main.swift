// Copyright 2026 Francisco Perdigon Romero and contributors
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

@preconcurrency import AppKit
@preconcurrency import Combine
import MacPocketKnifeCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private let controller = CaffeinateController.makeKeepAwake()
    private let unlockController = CaffeinateController.makeKeepUnlocked()
    // Disable launch notifications and permission prompts during the quit smoke test.
    private let localNotifier = LocalNotifier(bundleIdentifier: QuitSelfTest.isRequested ? nil : Bundle.main.bundleIdentifier)
    private let settings = SettingsModel(
        store: UserDefaultsSettingsStore(defaults: .standard), secrets: KeychainSecretStore()
    )
    private lazy var updates = UpdateController(
        preferences: { [unowned self] in
            UpdatePreferences(channel: settings.settings.updateChannel,
                              automatically: settings.settings.checkForUpdatesAutomatically,
                              skippedVersion: settings.settings.skippedVersion)
        },
        skipVersion: { [unowned self] in settings.settings.skippedVersion = $0 },
        beforeQuit: { [unowned self] in
            await screenRecording.stopAndWait()
            await audioRecording.stopAndWait()
            // The controller saves every state change. Re-save the current deadline and flush
            // before quitting so the replacement restores precisely the same assertion state.
            let defaults = UserDefaults.standard
            let store = UserDefaultsKeepAwakeStateStore(defaults: defaults)
            store.save(controller.isActive ? KeepAwakeState(isActive: true, expiryDate: controller.expiryDate) : nil)
            let unlockStore = UserDefaultsKeepAwakeStateStore(
                defaults: defaults, key: CaffeinateController.keepUnlockedStateKey
            )
            let unlockState = KeepAwakeState(isActive: true, expiryDate: unlockController.expiryDate)
            unlockStore.save(unlockController.isActive ? unlockState : nil)
            defaults.synchronize()
        }
    )
    private lazy var dictation = DictationController.make(
        speech: AppleSpeechTranscriber(), pasteboard: SystemPasteboard(), notices: localNotifier
    )
    private let recordingGate = RecordingSessionGate()
    private lazy var audioRecording = AudioRecordingController(
        factory: AudioRecordingFactoryImpl(), disk: RecordingDiskSpace(), files: RecordingFiles(),
        scheduler: KeepAwakeScheduler(), notices: localNotifier, gate: recordingGate
    )
    private lazy var screenRecording = ScreenRecordingController.make(
        factory: RecordingFactory(), displays: RecordingDisplays(), picker: RecordingPicker(), permission: ScreenRecordingPermission(),
        disk: RecordingDiskSpace(), files: RecordingFiles(), notices: localNotifier, gate: recordingGate
    )
    private var isTerminating = false
    private var terminationReplied = false
    private var terminationWatchdog: Timer?
    private lazy var hotkey = GlobalHotkey()
    private var settingsSubscription: AnyCancellable?
    private var hotkeyPreferences: String?
    private var engine: AssistantEngine?
    private var settingsWindow: SettingsWindowController?
    private var audioOptionsWindow: AudioRecordingOptionsWindowController?
    private var recordingOptionsWindow: RecordingOptionsWindowController?
    private let statusLine = NSMenuItem(title: "Reading power state…", action: nil, keyEquivalent: "")
    private let blockersLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let keepAwake = NSMenuItem(title: "Keep awake", action: nil, keyEquivalent: "")
    private let keepUnlocked = NSMenuItem(title: "Keep unlocked", action: nil, keyEquivalent: "")
    private let dictate = NSMenuItem(title: "Dictate", action: nil, keyEquivalent: "")
    private let recordAudio = NSMenuItem(title: "Record audio…", action: nil, keyEquivalent: "")
    private let recordScreen = NSMenuItem(title: "Record screen…", action: nil, keyEquivalent: "")
    private let screenshot = NSMenuItem(title: "Screenshot to clipboard…", action: nil, keyEquivalent: "")
    private var screenshotRunning = false
    private let authorization = NSMenuItem(title: "Notifications: checking…", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        let enabled = settings.settings.resetPermissionsAfterUpdates
        let channel = BuildInfo.current.channel
        let skipReset = QuitSelfTest.isRequested
        Task { @MainActor [self] in
            let didReset = await Task.detached(priority: .userInitiated) {
                guard !skipReset,
                      Bundle.main.bundleIdentifier == PermissionResetAfterUpdate.bundleIdentifier else { return false }
                return PermissionResetAfterUpdate().run(enabled: enabled, channel: channel)
            }.value
            guard !isTerminating else { return }
            finishLaunching(didResetPermissions: didReset)
        }
    }

    private func finishLaunching(didResetPermissions: Bool) {
        if QuitSelfTest.isRequested {
            print("quit-selftest: applicationDidFinishLaunching")
            fflush(stdout)
        }
        QuitSelfTest.trace("engine init start")
        let engine = AssistantEngine(
            powerMonitor: IOKitPowerMonitor(), assertionProvider: IOKitAssertionProvider(),
            classifier: ProcessClassifier(processTable: SysctlProcessTable()),
            caffeinateController: controller, keepUnlockedController: unlockController,
            channels: [localNotifier, TelegramNotifier(settings: settings, secrets: KeychainSecretStore())],
            terminator: SignalProcessTerminator(), settings: settings
        )
        QuitSelfTest.trace("engine init done")
        QuitSelfTest.trace("status item creation start")
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        QuitSelfTest.trace("status item creation done; image setup start")
        let menuBarImage = NSImage(named: "MenuBarIcon") ?? Bundle.main.resourceURL.flatMap {
            NSImage(contentsOf: $0.appendingPathComponent("MenuBarIcon.png"))
        }
        if let image = menuBarImage {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            item.button?.image = image
        } else {
            let image = NSImage(systemSymbolName: "cup.and.saucer", accessibilityDescription: AppInfo.name)
            image?.isTemplate = true
            item.button?.image = image
        }

        QuitSelfTest.trace("image setup done; menu construction start")
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        blockersLine.isEnabled = false
        blockersLine.isHidden = true
        menu.addItem(blockersLine)
        keepAwake.target = self
        keepAwake.action = #selector(toggleKeepAwake)
        menu.addItem(keepAwake)
        keepUnlocked.target = self
        keepUnlocked.action = #selector(toggleKeepUnlocked)
        keepUnlocked.toolTip = "Keeps the display awake so the Mac does not lock from inactivity. Manual lock (Ctrl-Cmd-Q), closing the lid and password policies still apply."
        menu.addItem(keepUnlocked)
        dictate.target = self
        dictate.action = #selector(toggleDictation)
        menu.addItem(dictate)
        recordScreen.target = self
        recordScreen.action = #selector(toggleScreenRecording)
        menu.addItem(recordScreen)
        recordAudio.target = self
        recordAudio.action = #selector(toggleAudioRecording)
        menu.addItem(recordAudio)
        screenshot.target = self
        screenshot.action = #selector(captureScreenshot)
        menu.addItem(screenshot)
        let recordings = NSMenuItem(title: "Show recordings and screenshots in Finder", action: #selector(showRecordings), keyEquivalent: "")
        recordings.target = self
        menu.addItem(recordings)
        authorization.isEnabled = false
        menu.addItem(authorization)
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        let aboutItem = NSMenuItem(title: "About MacPocketKnife", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)
        QuitSelfTest.trace("updates menu item start")
        menu.addItem(updates.menuItem())
        QuitSelfTest.trace("updates menu item done")
        let quit = NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
        QuitSelfTest.trace("menu construction done; hotkey wiring start")

        dictation.onChange = { [weak self] in self?.refreshStatus() }
        QuitSelfTest.trace("dictation wiring done")
        audioRecording.onChange = { [weak self] in self?.refreshStatus() }
        screenRecording.onChange = { [weak self] in self?.refreshStatus() }
        QuitSelfTest.trace("screen recording wiring done")
        hotkey.actions[1] = { [weak self] in self?.toggleDictation() }
        hotkey.actions[2] = { [weak self] in
            guard let self else { return }
            self.recordingOptionsWindow?.close()
            self.screenRecording.toggle(settings: self.settings.settings)
        }
        QuitSelfTest.trace("hotkey wiring done; settings subscription start")
        settingsSubscription = settings.$settings.sink { [weak self] value in
            self?.configureHotkey(value)
        }
        QuitSelfTest.trace("settings subscription done")
        self.engine = engine
        engine.onChange = { [weak self] in self?.refreshStatus() }
        QuitSelfTest.trace("controller restore start")
        controller.restoreIfNeeded()
        QuitSelfTest.trace("controller restore done; unlock controller restore start")
        unlockController.restoreIfNeeded()
        QuitSelfTest.trace("unlock controller restore done; update check start")
        if !QuitSelfTest.isRequested {
            updates.checkInBackgroundIfDue()
        }
        QuitSelfTest.trace("update check done; settings launch actions start")
        if !QuitSelfTest.isRequested, CommandLine.arguments.contains("--show-settings") { showSettings() }
        QuitSelfTest.trace("settings launch actions done; controller wiring start")
        for controller in [controller, unlockController] {
            controller.onChange = { [weak self] _ in
                self?.refreshStatus()
                Task { @MainActor [weak self] in await self?.engine?.evaluate() }
            }
        }
        QuitSelfTest.trace("controller wiring done; engine start task creation start")
        Task { @MainActor in
            QuitSelfTest.trace("engine.start start")
            await engine.start()
            QuitSelfTest.trace("engine.start done; notification authorization start")
            // The system authorization state persists across launches.
            updateAuthorization(await localNotifier.requestAuthorizationIfNeeded())
            if didResetPermissions {
                await localNotifier.deliver(NoticeComposer().composePermissionResetAfterUpdate())
            }
            QuitSelfTest.trace("notification authorization done")
        }
        QuitSelfTest.trace("engine start task created")
        QuitSelfTest.trace("didFinishLaunching done")
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if isTerminating { return .terminateLater }
        let screenIdle = screenRecording.state == .idle || screenRecording.state == .error
        let audioIdle = audioRecording.state == .idle || audioRecording.state == .error
        if screenIdle && audioIdle { return .terminateNow }
        isTerminating = true
        // terminate() can nest AppKit's modal loop inside a main-queue callback.
        // Main-actor tasks may then starve; a common-mode timer still fires.
        let watchdog = Timer(timeInterval: 8, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.finishTermination(sender) }
        }
        terminationWatchdog = watchdog
        RunLoop.main.add(watchdog, forMode: .common)
        Task { @MainActor in
            await screenRecording.stopAndWait()
            await audioRecording.stopAndWait()
            finishTermination(sender)
        }
        return .terminateLater
    }

    private func finishTermination(_ sender: NSApplication) {
        guard !terminationReplied else { return }
        terminationReplied = true
        terminationWatchdog?.invalidate()
        terminationWatchdog = nil
        sender.reply(toApplicationShouldTerminate: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppLog.shared.info(category: "app", "Quit")
        dictation.discard()
        hotkey.shutdown()
        engine?.stop()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshStatus()
        Task { @MainActor in updateAuthorization(await localNotifier.authorizationState()) }
    }

    private func refreshStatus() {
        statusLine.title = engine?.statusText ?? "Reading power state…"
        let blockers = engine?.blockersText
        blockersLine.title = blockers ?? ""
        blockersLine.isHidden = blockers == nil
        keepAwake.state = controller.isActive ? .on : .off
        keepUnlocked.state = unlockController.isActive ? .on : .off
        let recording = dictation.state == .recording
        let active = recording || dictation.state == .starting
        let label = active ? "Stop dictation" : "Dictate"
        let shortcut = settings.settings.dictationHotkeyEnabled ? " (⌃⌥⌘\(settings.settings.dictationHotkeyKey))" : ""
        dictate.title = label + shortcut
        dictate.state = active ? .on : .off
        dictate.toolTip = recording ? "\(dictation.wordCount) words transcribed" : "Transcribe speech on this Mac and copy it to the clipboard."
        let folderPath = settings.settings.validated().screenRecordingFolder
        screenshot.toolTip = SaveLocationText.screenshotTooltip(folderPath: folderPath)
        recordScreen.toolTip = SaveLocationText.recordingTooltip(folderPath: folderPath)
        recordAudio.toolTip = SaveLocationText.recordingTooltip(folderPath: folderPath)
        let screenActive = screenRecording.state == .recording
        let screenBusy = screenActive || screenRecording.state == .starting || screenRecording.state == .stopping
        let screenLabel = screenBusy ? "Stop recording" : "Record screen…"
        let screenKey = settings.settings.screenRecordingHotkeyKey
        let screenShortcut = settings.settings.screenRecordingHotkeyEnabled ? " (⌃⌥⌘\(screenKey))" : ""
        recordScreen.title = screenLabel + screenShortcut
        recordScreen.state = screenBusy ? .on : .off
        recordScreen.isEnabled = screenRecording.state != .stopping
        let audioActive = audioRecording.state == .recording
        let audioBusy = audioActive || audioRecording.state == .starting || audioRecording.state == .stopping
        recordAudio.title = audioBusy ? "Stop audio recording" : "Record audio…"
        recordAudio.state = audioBusy ? .on : .off
        recordAudio.isEnabled = audioRecording.state != .stopping
        var indicators = recording ? " ●" : ""
        if screenActive { indicators += " ⏺ " + screenRecording.elapsedTitle }
        if audioActive { indicators += " ⏺ " + audioRecording.elapsedTitle }
        statusItem?.length = (recording || screenActive || audioActive) ? NSStatusItem.variableLength : NSStatusItem.squareLength
        statusItem?.button?.attributedTitle = NSAttributedString(
            string: indicators, attributes: [.foregroundColor: NSColor.systemRed]
        )
        statusItem?.button?.imagePosition = .imageLeading
    }

    private func updateAuthorization(_ state: AuthorizationState) {
        authorization.target = self
        authorization.action = nil
        authorization.isEnabled = false
        switch state {
        case .authorized: authorization.title = "Notifications: authorized"
        case .notDetermined: authorization.title = "Notifications: not requested"
        case .unavailable: authorization.title = "Notifications: unavailable"
        case .denied:
            authorization.title = "Notifications denied — Open System Settings…"
            authorization.action = #selector(openNotificationSettings)
            authorization.isEnabled = true
        }
    }

    @objc private func toggleKeepAwake() {
        if controller.isActive {
            controller.deactivate()
        } else {
            controller.activate(duration: settings.settings.keepAwakeDefaultDuration)
        }
    }

    @objc private func toggleKeepUnlocked() {
        if unlockController.isActive {
            unlockController.deactivate()
        } else {
            unlockController.activate(duration: settings.settings.keepAwakeDefaultDuration)
        }
    }

    private func configureHotkey(_ value: AppSettings) {
        QuitSelfTest.trace("configureHotkey start")
        defer { QuitSelfTest.trace("configureHotkey done") }
        let dictationSignature = "\(value.dictationHotkeyEnabled)-\(value.dictationHotkeyKey)"
        let screenSignature = "\(value.screenRecordingHotkeyEnabled)-\(value.screenRecordingHotkeyKey)"
        let signature = dictationSignature + screenSignature
        guard signature != hotkeyPreferences else { return }
        hotkeyPreferences = signature
        hotkey.unregister()
        let registered = hotkey.register(id: 1, enabled: value.dictationHotkeyEnabled, key: value.dictationHotkeyKey)
        settings.dictationHotkeyError = registered ? nil : "Dictation shortcut is unavailable. Choose another key in Settings > Tools > Dictation."
        if let message = settings.dictationHotkeyError {
            Task { await localNotifier.deliver(Notice(kind: .info, title: "Dictation shortcut unavailable", body: message)) }
        }
        let screenRegistered: Bool
        if value.screenRecordingHotkeyConflicts {
            screenRegistered = false
            settings.screenRecordingHotkeyError = "Choose a screen recording key different from the Dictation key."
        } else {
            screenRegistered = hotkey.register(id: 2, enabled: value.screenRecordingHotkeyEnabled, key: value.screenRecordingHotkeyKey)
            settings.screenRecordingHotkeyError = screenRegistered ? nil : "Screen recording shortcut is unavailable. Choose another key in Settings > Tools."
        }
        if !screenRegistered, let message = settings.screenRecordingHotkeyError {
            Task { await localNotifier.deliver(Notice(kind: .info, title: "Screen recording shortcut unavailable", body: message)) }
        }
        // Published settings arrive before the stored value changes.
        Task { @MainActor [weak self] in self?.refreshStatus() }
    }

    @objc private func toggleDictation() {
        let locale: Locale
        if let identifier = settings.settings.dictationLanguage {
            locale = Locale(identifier: identifier)
        } else {
            locale = Locale.current
        }
        dictation.toggle(locale: locale)
    }

    @objc private func toggleScreenRecording() {
        switch screenRecording.state {
        case .starting, .recording, .stopping:
            screenRecording.toggle(settings: settings.settings)
        case .idle, .error:
            if recordingOptionsWindow == nil {
                recordingOptionsWindow = RecordingOptionsWindowController(model: settings) { [weak self] target in
                    guard let self else { return }
                    self.screenRecording.toggle(settings: self.settings.settings, target: target)
                }
            }
            recordingOptionsWindow?.show()
        }
    }

    @objc private func toggleAudioRecording() {
        switch audioRecording.state {
        case .starting, .recording, .stopping:
            audioRecording.toggle(settings: settings.settings)
        case .idle, .error:
            // Rebuild to reflect the result of the most recent capture permission attempt.
            audioOptionsWindow?.close()
            audioOptionsWindow = AudioRecordingOptionsWindowController(model: settings,
                screenPermissionDenied: audioRecording.screenPermissionDenied) { [weak self] in
                    guard let self else { return }
                    self.audioRecording.toggle(settings: self.settings.settings)
                }
            audioOptionsWindow?.show()
        }
    }

    @objc private func captureScreenshot() {
        guard !screenshotRunning else { return }
        screenshotRunning = true
        screenshot.isEnabled = false
        let folderPath = settings.settings.validated().screenRecordingFolder
        let saver = ScreenshotSaver(folderPath: folderPath, source: PasteboardScreenshotSource())
        let capture = ScreenshotToClipboard(clipboardChangeCount: { NSPasteboard.general.changeCount }, saver: saver)
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = capture.capture()
            await self?.finishScreenshot(result)
        }
    }

    private func finishScreenshot(_ result: ScreenshotResult) async {
        screenshotRunning = false
        screenshot.isEnabled = true
        switch result {
        case .copied:
            await localNotifier.deliver(Notice(kind: .info, title: "Screenshot copied", body: "Paste it with Command-V."))
        case .copiedAndSaved:
            await localNotifier.deliver(Notice(kind: .info, title: "Screenshot copied and saved", body: "Paste it with Command-V. The PNG is in your recordings folder."))
        case .copiedButNotSaved:
            await localNotifier.deliver(Notice(kind: .info, title: "Screenshot copied (could not save a file)", body: "Paste it with Command-V."))
        case .cancelled:
            break
        case .failed:
            showScreenshotFailure()
        }
    }

    private func showScreenshotFailure() {
        let alert = NSAlert()
        alert.messageText = "Screenshot failed"
        alert.informativeText = "The screenshot could not be copied. Check that MacPocketKnife is allowed in Screen Recording."
        alert.addButton(withTitle: "Open Screen Recording Settings")
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn, let url = URL(string: PrivacyPane.screenRecording.settingsURLString) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func showRecordings() {
        screenRecording.showRecordings(folderPath: settings.settings.screenRecordingFolder)
    }

    @objc private func showSettings() {
        openSettings(tab: nil)
    }

    @objc private func showAbout() {
        openSettings(tab: .about)
    }

    private func openSettings(tab: SettingsView.Tab?) {
        settings.connectedRecordingDisplays = RecordingDisplays().connectedDisplays()
        if settingsWindow == nil { settingsWindow = SettingsWindowController(model: settings, checkForUpdates: { [weak self] in self?.updates.checkNow() }) }
        settingsWindow?.show(tab: tab)
    }

    @objc private func openNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

RecordingSelfTest.runIfRequested()
QuitSelfTest.runIfRequested()

// Read-only CLI output must not depend on the AppKit launch event loop.
if CommandLine.arguments.contains("--print-status") {
    let power = IOKitPowerMonitor().current
    let estimate = IOKitBatteryEstimator().currentEstimate()
    let assertions = IOKitAssertionProvider().currentAssertions()
    let blockers = SleepBlockerSummary.names(assertions: assertions, ownPID: getpid())
    print(StatusLineFormatter.format(power: power, estimate: estimate))
    if let line = StatusLineFormatter.blockersLine(blockers: blockers) { print(line) }
    exit(0)
}

let build = BuildInfo.current
#if arch(arm64)
let architecture = "arm64"
#elseif arch(x86_64)
let architecture = "x86_64"
#else
let architecture = "unknown"
#endif
let system = ProcessInfo.processInfo.operatingSystemVersionString
AppLog.shared.info(category: "app", "Launch version=\(build.version) channel=\(build.channel) macOS=\(system) architecture=\(architecture)")

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
NSApp.setActivationPolicy(.accessory)
application.run()
