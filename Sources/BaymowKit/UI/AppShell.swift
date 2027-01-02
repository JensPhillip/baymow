import AppKit
import AVFoundation
import SwiftUI
import Combine
import BaymowCore

/// Applikationens livscyklus: hovedvindue, menulinje og sammenkobling af tjenesterne.
@MainActor
public final class AppShell: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let settings = SettingsStore()
    private let diagnostics = DiagnosticsService()
    private let capture = TextCaptureService()
    private let shortcuts = GlobalShortcutManager()
    private let voiceStore = VoiceStore()
    private lazy var piperBackend = PiperBackend(store: voiceStore)
    private lazy var piper = BackendSpeechEngine(backend: piperBackend)
    /// Freja og Søren (AP-105). Findes først, når brugeren selv har hentet dem.
    private lazy var plapreBackend = PlapreBackend(store: voiceStore)
    private lazy var plapre = BackendSpeechEngine(backend: plapreBackend)
    private lazy var downloader = ModelDownloader(store: voiceStore)
    private lazy var catalog = VoiceCatalog(engines: [piper, plapre, AppleSpeechEngine()], settings: settings)
    private lazy var sessions = ReadingSessionManager(catalog: catalog, settings: settings, diagnostics: diagnostics)
    private lazy var player = FloatingPlayer(sessions: sessions, settings: settings)
    private lazy var notices = NoticePresenter(settings: settings)
    /// Ordfremhævning (I1). Gør intet, før brugeren slår den til.
    private lazy var readingWindow = ReadingWindowController(sessions: sessions, settings: settings)
    /// Fremhævning direkte i teksten (I1). Gør intet, før brugeren slår den til.
    private lazy var inPlaceHighlighter = InPlaceHighlighter(sessions: sessions, settings: settings)
    private lazy var windowModel = MainWindowModel(settings: settings, catalog: catalog, downloader: downloader,
                                                       sampleEngines: [AppleSpeechEngine(), BackendSpeechEngine(backend: piperBackend),
                                                                       BackendSpeechEngine(backend: plapreBackend)])

    /// Stavehjælp (I12, AP-63). Gør intet, før brugeren slår den til.
    private let spellingSettings = SpellingSettings()
    private let spellingShortcut = GlobalShortcutManager()
    private lazy var spellingVoices: [SpeechEngine] = [AppleSpeechEngine(), BackendSpeechEngine(backend: piperBackend),
                                                       BackendSpeechEngine(backend: plapreBackend)]
    private lazy var spelling = SpellingController(
        capture: capture, settings: spellingSettings,
        speak: { [weak self] text, language, done in self?.speakSpelling(text, language: language, done: done) },
        stopSpeaking: { [weak self] in self?.spellingVoices.forEach { $0.stop() } },
        onFailure: { [weak self] notice in self?.present(notice) })
    private var spellingMenuItem: NSMenuItem?

    // Mail-svar (AP-71, idé I15).
    private let mailSettings = MailReplySettings()
    private let mailShortcut = GlobalShortcutManager()
    private lazy var mailReply = MailReplyController(
        settings: mailSettings, ai: spellingSettings.ai,
        speak: { [weak self] text, language, done in self?.speakSpelling(text, language: language, done: done) },
        stopSpeaking: { [weak self] in self?.spellingVoices.forEach { $0.stop() } },
        openSettings: { [weak self] in self?.openMainWindow(on: .mail) })
    private var mailMenuItem: NSMenuItem?

    // Sparring om mailen (AP-74).
    private let sparringShortcut = GlobalShortcutManager()
    private lazy var sparring = MailSparringController(
        settings: mailSettings, ai: spellingSettings.ai,
        speak: { [weak self] text, language, done in self?.speakSpelling(text, language: language, done: done) },
        stopSpeaking: { [weak self] in self?.spellingVoices.forEach { $0.stop() } },
        openSettings: { [weak self] in self?.openMainWindow(on: .ai) })
    private var sparringMenuItem: NSMenuItem?

    // Tekst fra skærmen (AP-75, idé I4).
    private let screenTextSettings = ScreenTextSettings()
    private let screenTextShortcut = GlobalShortcutManager()
    private lazy var screenText = ScreenTextController(settings: screenTextSettings) { [weak self] text in
        guard let self else { return nil }
        self.notices.dismiss()
        if let notice = self.sessions.start(text: text, sourceAppName: "Skærmen", sourceBundleID: nil, triggeredAt: Date()) {
            return notice
        }
        self.player.show()
        return nil
    }
    private var screenTextMenuItem: NSMenuItem?

    // Skrivehjælp (AP-79, idé I11): læs sætningen før markøren.
    private let writingSettings = WritingHelpSettings()
    /// Eksamenstilstand (AP-80). Spærren selv er `ExamGate`; denne holder siden Eksamen opdateret.
    private let examSettings = ExamModeSettings()
    private let writingShortcut = GlobalShortcutManager()
    private lazy var writing = WritingHelpController(
        settings: writingSettings, capture: capture,
        read: { [weak self] text, appName, bundleID in
            guard let self else { return nil }
            self.notices.dismiss()
            if let notice = self.sessions.start(text: text, sourceAppName: appName ?? "Skrivehjælp", sourceBundleID: bundleID,
                                                triggeredAt: Date()) {
                return notice
            }
            self.player.show()
            return nil
        },
        notify: { [weak self] message in
            guard let self else { return }
            self.notices.show(message: message, below: self.player.frame)
        },
        notifyNotice: { [weak self] notice in self?.present(notice) })
    private var writingMenuItem: NSMenuItem?

    // Knapbjælken (AP-77) og om tastaturgenvejene virker.
    private let controls = ActionBarSettings()
    private lazy var actionBar = ActionBarController(
        settings: controls,
        available: { [weak self] in self?.availableButtons() ?? [] },
        perform: { [weak self] button in self?.perform(button) },
        speak: { [weak self] text, language, done in self?.speakSpelling(text, language: language, done: done) },
        stopSpeaking: { [weak self] in self?.spellingVoices.forEach { $0.stop() } })

    private lazy var onboarding = OnboardingWindowController(
        model: OnboardingModel(settings: settings, catalog: catalog, sampleEngine: AppleSpeechEngine(), controls: controls,
                               purposes: purposes, icon: .shared))
    /// Hvad skal du bruge Baymow til? (AP-84). Har brugeren gennemført velkomsten før, ændres intet.
    private lazy var purposes = PurposeSettings(spelling: spellingSettings, writing: writingSettings,
                                                screenText: screenTextSettings, mail: mailSettings,
                                                alreadySetUp: settings.hasCompletedOnboarding)

    private var statusItem: NSStatusItem?
    private var readMenuItem: NSMenuItem?
    private var mainWindow: NSWindow?
    private var isReady = false
    private var cancellables: Set<AnyCancellable> = []
    private var isCapturing = false
    private var shortcutRegistrationFailed = false

    public override init() { super.init() }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        diagnostics.record(.appLaunched)
        buildMainMenu()
        buildStatusItem()

        // Gåsen eller det diskrete ikon (AP-97). Skifter straks i menulinjen og Dock.
        AppIconSettings.shared.$choice.removeDuplicates().sink { [weak self] choice in
            self?.statusItem?.button?.image = choice.menuBarImage
            NSApp.applicationIconImage = choice.dockImage
        }.store(in: &cancellables)

        downloader.onChange = { [weak self] in
            guard let self else { return }
            for voice in DownloadableVoice.catalog where !self.downloader.isInstalled(voice) {
                if voice.engineID == self.plapreBackend.backendID { self.plapreBackend.unload() }
                self.piperBackend.unload(voiceID: voice.id)
            }
            self.catalog.refresh()
            self.prepareNeuralVoices()
        }
        prepareNeuralVoices()

        // AI-stemmer følger eksamenstilstand (AP-105): slås den til, går oplæsningen straks tilbage til Macens stemme.
        // `receive(on:)`, fordi indstillingen først er gemt, når `sink` ellers ville være kaldt.
        examSettings.$isOn.combineLatest(examSettings.$allowed).dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.catalog.refresh() }.store(in: &cancellables)
        purposes.hasAIVoice = { [voiceStore] in voiceStore.installed().contains(where: \.isAI) }

        // Henter brugeren en systemstemme (fx Sara (forbedret)), skal den kunne bruges uden genstart.
        NotificationCenter.default.addObserver(forName: AVSpeechSynthesizer.availableVoicesDidChangeNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.catalog.refresh() }
        }

        _ = readingWindow
        _ = inPlaceHighlighter

        shortcuts.onTrigger = { [weak self] in self?.readSelection() }
        settings.$shortcut.removeDuplicates().sink { [weak self] shortcut in
            self?.registerShortcut(shortcut)
        }.store(in: &cancellables)

        spellingShortcut.onTrigger = { [weak self] in self?.spelling.run() }
        spellingSettings.$isEnabled.removeDuplicates().sink { [weak self] enabled in
            self?.setSpellingEnabled(enabled)
        }.store(in: &cancellables)
        mailShortcut.onTrigger = { [weak self] in self?.runMailReply() }
        mailSettings.$isEnabled.removeDuplicates().sink { [weak self] enabled in
            self?.setMailEnabled(enabled)
        }.store(in: &cancellables)
        mailSettings.$shortcut.removeDuplicates().dropFirst().sink { [weak self] shortcut in
            guard let self else { return }
            self.mailMenuItem?.title = menuTitle("Svar på mail", shortcut)
            if self.mailSettings.isEnabled { self.setMailEnabled(true, shortcut: shortcut) }
        }.store(in: &cancellables)
        screenTextShortcut.onTrigger = { [weak self] in self?.screenText.run() }
        screenTextSettings.$isEnabled.removeDuplicates().sink { [weak self] enabled in
            self?.setScreenTextEnabled(enabled)
        }.store(in: &cancellables)
        screenTextSettings.$shortcut.removeDuplicates().dropFirst().sink { [weak self] shortcut in
            guard let self else { return }
            self.screenTextMenuItem?.title = menuTitle("Læs tekst fra skærmen", shortcut)
            if self.screenTextSettings.isEnabled { self.setScreenTextEnabled(true, shortcut: shortcut) }
        }.store(in: &cancellables)
        writingShortcut.onTrigger = { [weak self] in self?.writing.run() }
        writingSettings.$isEnabled.removeDuplicates().sink { [weak self] enabled in
            self?.setWritingEnabled(enabled)
        }.store(in: &cancellables)
        writingSettings.$shortcut.removeDuplicates().dropFirst().sink { [weak self] shortcut in
            guard let self else { return }
            self.writingMenuItem?.title = self.menuTitle("Læs det, jeg skrev", shortcut)
            if self.writingSettings.isEnabled { self.setWritingEnabled(true, shortcut: shortcut) }
        }.store(in: &cancellables)
        sparringShortcut.onTrigger = { [weak self] in self?.runSparring() }
        mailSettings.$sparringEnabled.removeDuplicates().sink { [weak self] enabled in
            self?.setSparringEnabled(enabled)
        }.store(in: &cancellables)
        mailSettings.$sparringShortcut.removeDuplicates().dropFirst().sink { [weak self] shortcut in
            guard let self else { return }
            self.sparringMenuItem?.title = menuTitle("Sparring om mail", shortcut)
            if self.mailSettings.sparringEnabled { self.setSparringEnabled(true, shortcut: shortcut) }
        }.store(in: &cancellables)
        // Ny stavegenvej: registrér den igen og ret menuen. Siderne læser selv den samme værdi.
        spellingSettings.$shortcut.removeDuplicates().dropFirst().sink { [weak self] shortcut in
            guard let self else { return }
            self.spellingMenuItem?.title = menuTitle("Ret stavning", shortcut)
            if self.spellingSettings.isEnabled { self.setSpellingEnabled(true, shortcut: shortcut) }
        }.store(in: &cancellables)

        // Knapbjælken og tasterne: slås knapperne eller tasterne til eller fra, registreres genvejene igen.
        controls.$isEnabled.combineLatest(controls.$keysEnabled).dropFirst().removeDuplicates { $0 == $1 }
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.applyKeys() }
            }.store(in: &cancellables)
        actionBar.refresh()

        // Første opstart: velkomstvinduet. Senere, hvis adgangen mangler: hovedvinduet, der forklarer det.
        if !settings.hasCompletedOnboarding {
            showOnboarding()
        } else if !TextCaptureService.hasPermission {
            showMainWindow()
        }
        isReady = true
        if windowModel.voiceOffer != nil { openMainWindow(on: .voices) }
    }

    /// Et tryk på "Tilføj til Baymow" på hjemmesiden (AP-106). Viser kun spørgsmålet; intet hentes, før brugeren svarer ja.
    /// Starter linket selve Baymow, kan det komme, før appen er klar, og så venter det.
    public func application(_ application: NSApplication, open urls: [URL]) {
        guard let offer = urls.lazy.compactMap({ VoiceLink.offer(for: $0) }).first else { return }
        windowModel.voiceOffer = offer
        if isReady { openMainWindow(on: .voices) }
    }

    /// Uden dette kan Baymow "lukke uventet", hvis man afslutter midt i en oplæsning med Freja eller Søren (AP-105).
    public func applicationWillTerminate(_ notification: Notification) { plapreBackend.prepareForQuit() }

    /// Appen fortsætter i menulinjen og lytter efter genvejen, når hovedvinduet lukkes.
    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    /// Indlæser de valgte neurale stemmer på forhånd, så første oplæsning starter uden ventetid.
    private func prepareNeuralVoices() {
        for language in Language.allCases {
            if let voice = catalog.voice(for: language), voice.engineID == piper.engineID { piper.prepare(voice) }
        }
    }

    // MARK: - Oplæsning

    private func readSelection() {
        guard !isCapturing else { return }
        isCapturing = true
        let triggeredAt = Date()
        notices.dismiss()

        // Markeret tekst i Baymows eget vindue (eksempelteksten i "Kom i gang").
        if let own = OwnWindowSelection.text() {
            isCapturing = false
            if let notice = sessions.start(text: own, sourceAppName: "Baymow", sourceBundleID: Bundle.main.bundleIdentifier,
                                           triggeredAt: triggeredAt) {
                present(notice)
            } else {
                player.show()
                onboarding.model.readingStarted()
            }
            return
        }

        Task {
            let result = await capture.capture()
            isCapturing = false
            switch result {
            case .success(let captured):
                diagnostics.record(.captureSucceeded, sourceBundleID: captured.sourceBundleID, method: captured.method,
                                   milliseconds: Int(Date().timeIntervalSince(triggeredAt) * 1000))
                if let notice = sessions.start(text: captured.text, sourceAppName: captured.sourceAppName,
                                               sourceBundleID: captured.sourceBundleID, triggeredAt: triggeredAt) {
                    present(notice)
                } else {
                    player.show()
                    onboarding.model.readingStarted()
                    inPlaceHighlighter.begin(captured: captured.text, anchor: captured.anchor)
                }
            case .failure(let failure):
                switch failure.notice {
                case .noSelection: diagnostics.record(.captureNoSelection, sourceBundleID: failure.sourceBundleID)
                case .noPermission: diagnostics.record(.captureNoPermission, sourceBundleID: failure.sourceBundleID)
                case .unsupported, .noVoice, .tooLong: diagnostics.record(.captureUnsupported, sourceBundleID: failure.sourceBundleID)
                }
                present(failure.notice)
            }
        }
    }

    /// Stavehjælpens genvej er kun registreret, når brugeren har slået den til.
    private func setSpellingEnabled(_ enabled: Bool, shortcut: Shortcut? = nil) {
        spellingMenuItem?.isHidden = !enabled
        actionBar.refresh()
        guard enabled else {
            spellingShortcut.unregister()
            spellingSettings.shortcutFailed = false
            spelling.close()
            return
        }
        guard controls.keysActive else { // brugeren har slået tasterne fra; knapperne virker
            spellingShortcut.unregister()
            spellingSettings.shortcutFailed = false
            return
        }
        let ok = spellingShortcut.register(shortcut ?? spellingSettings.shortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        spellingSettings.shortcutFailed = !ok
    }

    /// Mail-svarets genvej er kun registreret, når brugeren har slået det til.
    private func setMailEnabled(_ enabled: Bool, shortcut: Shortcut? = nil) {
        mailMenuItem?.isHidden = !enabled
        actionBar.refresh()
        guard enabled else {
            mailShortcut.unregister()
            mailSettings.shortcutFailed = false
            mailReply.close()
            return
        }
        guard controls.keysActive else { // brugeren har slået tasterne fra; knapperne virker
            mailShortcut.unregister()
            mailSettings.shortcutFailed = false
            return
        }
        let ok = mailShortcut.register(shortcut ?? mailSettings.shortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        mailSettings.shortcutFailed = !ok
    }

    @objc private func mailReplyFromMenu() { runMailReply() }

    /// Sparringens genvej er kun registreret, når brugeren har slået den til.
    private func setSparringEnabled(_ enabled: Bool, shortcut: Shortcut? = nil) {
        sparringMenuItem?.isHidden = !enabled
        actionBar.refresh()
        guard enabled else {
            sparringShortcut.unregister()
            mailSettings.sparringShortcutFailed = false
            sparring.close()
            return
        }
        guard controls.keysActive else { // brugeren har slået tasterne fra; knapperne virker
            sparringShortcut.unregister()
            mailSettings.sparringShortcutFailed = false
            return
        }
        let ok = sparringShortcut.register(shortcut ?? mailSettings.sparringShortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        mailSettings.sparringShortcutFailed = !ok
    }

    @objc private func sparringFromMenu() { runSparring() }

    /// Genvejen til tekst fra skærmen er kun registreret, når brugeren har slået den til.
    private func setScreenTextEnabled(_ enabled: Bool, shortcut: Shortcut? = nil) {
        screenTextMenuItem?.isHidden = !enabled
        actionBar.refresh()
        guard enabled else {
            screenTextShortcut.unregister()
            screenTextSettings.shortcutFailed = false
            screenText.close()
            return
        }
        guard controls.keysActive else { // brugeren har slået tasterne fra; knapperne virker
            screenTextShortcut.unregister()
            screenTextSettings.shortcutFailed = false
            return
        }
        let ok = screenTextShortcut.register(shortcut ?? screenTextSettings.shortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        screenTextSettings.shortcutFailed = !ok
    }

    @objc private func screenTextFromMenu() { screenText.run() }

    /// Mail-svar og sparring bruger AI via internet: eksamenstilstand spærrer dem, før der læses noget (AP-80).
    private func runMailReply() {
        guard ExamGate.permits(.mailReply) else { notices.show(message: ExamGate.blockedMessage(.mailReply)); return }
        mailReply.run()
    }

    private func runSparring() {
        guard ExamGate.permits(.sparring) else { notices.show(message: ExamGate.blockedMessage(.sparring)); return }
        sparring.run()
    }

    /// Genvejen til skrivehjælpen er kun registreret, når brugeren har slået den til.
    private func setWritingEnabled(_ enabled: Bool, shortcut: Shortcut? = nil) {
        writingMenuItem?.isHidden = !enabled
        actionBar.refresh()
        guard enabled, controls.keysActive else {
            writingShortcut.unregister()
            writingSettings.shortcutFailed = false
            return
        }
        let ok = writingShortcut.register(shortcut ?? writingSettings.shortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        writingSettings.shortcutFailed = !ok
    }

    @objc private func writingFromMenu() { writing.run() }

    /// Læser et ord eller den rettede tekst op med den valgte stemme for sproget.
    private func speakSpelling(_ text: String, language: Language, done: @escaping @MainActor () -> Void) {
        spellingVoices.forEach { $0.stop() }
        guard let voice = catalog.voice(for: language),
              let engine = spellingVoices.first(where: { $0.engineID == voice.engineID }) else { done(); return }
        engine.speak(engine.spokenText(text, language: language), voice: voice, rate: settings.rate) { event in
            switch event {
            case .finished, .failed: Task { @MainActor in done() }
            default: break
            }
        }
    }

    @objc private func spellCheckFromMenu() { spelling.run() }

    private func present(_ notice: Notice) {
        notices.show(notice, below: player.frame) { [weak self] in self?.showMainWindow() }
    }

    private func registerShortcut(_ shortcut: Shortcut) {
        readMenuItem?.title = menuTitle("Læs markeret tekst", shortcut)
        guard controls.keysActive else {
            shortcuts.unregister()
            if shortcutRegistrationFailed { shortcutRegistrationFailed = false; refreshMainWindowContent() }
            return
        }
        let ok = shortcuts.register(shortcut)
        if !ok { diagnostics.record(.hotkeyRegistrationFailed) }
        if shortcutRegistrationFailed != !ok {
            shortcutRegistrationFailed = !ok
            refreshMainWindowContent()
        }
    }

    /// Menupunktets titel: tasterne står kun i parentes, når de virker.
    private func menuTitle(_ title: String, _ shortcut: Shortcut) -> String {
        controls.keysActive ? "\(title) (\(shortcut.displayString))" : title
    }

    private func refreshMenuTitles() {
        readMenuItem?.title = menuTitle("Læs markeret tekst", settings.shortcut)
        writingMenuItem?.title = menuTitle("Læs det, jeg skrev", writingSettings.shortcut)
        screenTextMenuItem?.title = menuTitle("Læs tekst fra skærmen", screenTextSettings.shortcut)
        spellingMenuItem?.title = menuTitle("Ret stavning", spellingSettings.shortcut)
        mailMenuItem?.title = menuTitle("Svar på mail", mailSettings.shortcut)
        sparringMenuItem?.title = menuTitle("Sparring om mail", mailSettings.sparringShortcut)
    }

    /// Tasterne til eller fra: alle genveje registreres igen (eller fjernes).
    private func applyKeys() {
        registerShortcut(settings.shortcut)
        setSpellingEnabled(spellingSettings.isEnabled)
        setMailEnabled(mailSettings.isEnabled)
        setSparringEnabled(mailSettings.sparringEnabled)
        setScreenTextEnabled(screenTextSettings.isEnabled)
        setWritingEnabled(writingSettings.isEnabled)
        refreshMenuTitles()
    }

    /// Knapperne, der kan vises: læs op altid, resten når funktionen er slået til.
    private func availableButtons() -> Set<ActionBarButton> {
        var buttons: Set<ActionBarButton> = [.read]
        if screenTextSettings.isEnabled { buttons.insert(.screenText) }
        if writingSettings.isEnabled { buttons.insert(.writing) }
        if spellingSettings.isEnabled { buttons.insert(.spelling) }
        if mailSettings.isEnabled { buttons.insert(.mailReply) }
        if mailSettings.sparringEnabled { buttons.insert(.sparring) }
        return buttons
    }

    /// En knap på bjælken gør det samme som genvejen.
    private func perform(_ button: ActionBarButton) {
        switch button {
        case .read: readSelection()
        case .screenText: screenText.run()
        case .writing: writing.run()
        case .spelling: spelling.run()
        case .mailReply: runMailReply()
        case .sparring: runSparring()
        }
    }

    // MARK: - Vinduer og menuer

    private func openMainWindow(on page: MainPage) {
        windowModel.page = page
        showMainWindow()
    }

    @objc public func showMainWindow() {
        if mainWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 780, height: 600),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false
            )
            window.title = "Baymow"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            window.setFrameAutosaveName("BaymowMainWindow2") // Nyt navn: det nye design er bredere (AP-62).
            mainWindow = window
            refreshMainWindowContent()
        }
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    private func refreshMainWindowContent() {
        mainWindow?.contentView = NSHostingView(rootView: MainView(
            model: windowModel, settings: settings, catalog: catalog, downloader: downloader,
            spelling: spellingSettings, ai: spellingSettings.ai, mail: mailSettings, screenText: screenTextSettings,
            controls: controls, writing: writingSettings, exam: examSettings, shortcutRegistrationFailed: shortcutRegistrationFailed,
            purposes: purposes
        ))
    }

    @objc private func readSelectionFromMenu() { readSelection() }

    @objc public func showOnboarding() { onboarding.show() }

    @objc private func openExamPage() {
        windowModel.page = .exam
        showMainWindow()
    }

    @objc public func showAbout() { AboutBaymow.show() }

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = AppIconSettings.shared.choice.menuBarImage

        let menu = NSMenu()
        // Øverst, når eksamenstilstand er slået til (AP-87), så den ikke bliver glemt, når vinduet er lukket.
        let examItem = NSMenuItem(title: "Eksamenstilstand er slået til", action: #selector(openExamPage), keyEquivalent: "")
        examItem.target = self
        examItem.image = NSImage(systemSymbolName: "graduationcap.fill", accessibilityDescription: nil)
        menu.addItem(examItem)
        let examLine = NSMenuItem.separator()
        menu.addItem(examLine)
        examSettings.$isOn.sink { on in
            examItem.isHidden = !on
            examLine.isHidden = !on
        }.store(in: &cancellables)
        let read = NSMenuItem(title: "Læs markeret tekst", action: #selector(readSelectionFromMenu), keyEquivalent: "")
        read.target = self
        menu.addItem(read)
        readMenuItem = read
        let screenItem = NSMenuItem(title: menuTitle("Læs tekst fra skærmen", screenTextSettings.shortcut),
                                    action: #selector(screenTextFromMenu), keyEquivalent: "")
        screenItem.target = self
        screenItem.isHidden = !screenTextSettings.isEnabled
        menu.addItem(screenItem)
        screenTextMenuItem = screenItem
        let spell = NSMenuItem(title: menuTitle("Ret stavning", spellingSettings.shortcut),
                               action: #selector(spellCheckFromMenu), keyEquivalent: "")
        spell.target = self
        spell.isHidden = !spellingSettings.isEnabled
        menu.addItem(spell)
        spellingMenuItem = spell
        let mailItem = NSMenuItem(title: menuTitle("Svar på mail", mailSettings.shortcut),
                                  action: #selector(mailReplyFromMenu), keyEquivalent: "")
        mailItem.target = self
        mailItem.isHidden = !mailSettings.isEnabled
        menu.addItem(mailItem)
        mailMenuItem = mailItem
        let sparringItem = NSMenuItem(title: menuTitle("Sparring om mail", mailSettings.sparringShortcut),
                                      action: #selector(sparringFromMenu), keyEquivalent: "")
        sparringItem.target = self
        sparringItem.isHidden = !mailSettings.sparringEnabled
        menu.addItem(sparringItem)
        sparringMenuItem = sparringItem
        let writingItem = NSMenuItem(title: menuTitle("Læs det, jeg skrev", writingSettings.shortcut),
                                     action: #selector(writingFromMenu), keyEquivalent: "")
        writingItem.target = self
        writingItem.isHidden = !writingSettings.isEnabled
        menu.insertItem(writingItem, at: menu.index(of: read) + 1)
        writingMenuItem = writingItem
        menu.addItem(.separator())
        let open = NSMenuItem(title: "Åbn Baymow", action: #selector(showMainWindow), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        let welcome = NSMenuItem(title: "Kom i gang…", action: #selector(showOnboarding), keyEquivalent: "")
        welcome.target = self
        menu.addItem(welcome)
        let prefs = NSMenuItem(title: "Indstillinger…", action: #selector(showMainWindow), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(prefs)
        menu.addItem(.separator())
        let aboutItem = NSMenuItem(title: "Om Baymow", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)
        menu.addItem(NSMenuItem(title: "Afslut Baymow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    /// Minimal hovedmenu, så ⌘Q, ⌘W og ⌘, virker, når hovedvinduet er forrest.
    private func buildMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        let about = NSMenuItem(title: "Om Baymow", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())
        let prefs = NSMenuItem(title: "Indstillinger…", action: #selector(showMainWindow), keyEquivalent: ",")
        prefs.target = self
        appMenu.addItem(prefs)
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: "Skjul Baymow", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem(title: "Afslut Baymow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        main.addItem(appItem)

        // Rediger-menuen giver de almindelige genveje (⌘C, ⌘A …) i Baymows egne vinduer.
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Rediger")
        editMenu.addItem(NSMenuItem(title: "Fortryd", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Annuller fortryd", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: "Klip", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Kopiér", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Sæt ind", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Markér alt", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = editMenu
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Vindue")
        windowMenu.addItem(NSMenuItem(title: "Luk vindue", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem(title: "Minimer", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        NSApp.mainMenu = main
    }
}
