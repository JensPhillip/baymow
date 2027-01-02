import AppKit
import SwiftUI
import BaymowCore

/// Tilstand for hovedvinduet: tilladelser, optagelse af genvej og stemmeprøver.
@MainActor
final class MainWindowModel: ObservableObject {
    @Published var hasPermission = TextCaptureService.hasPermission
    /// Hvilken genvej der optages lige nu (`nil`: ingen).
    @Published var recording: ShortcutTarget?
    @Published var shortcutError: (target: ShortcutTarget, text: String)?
    var isRecordingShortcut: Bool { recording != nil }

    enum ShortcutTarget: Equatable { case read, writing, screenText, spelling, mail, sparring }
    /// Siden, der vises i hovedvinduet.
    @Published var page: MainPage = .start {
        didSet { if page.isSetting { lastSettingsPage = page } }
    }
    /// Den indstillingsside, "Indstillinger" nederst i sidebjælken åbner (den, brugeren sidst var på).
    private(set) var lastSettingsPage: MainPage = .features
    /// En stemme, man har trykket "Tilføj til Baymow" ved på hjemmesiden (AP-106).
    @Published var voiceOffer: VoiceLink.Offer?

    let settings: SettingsStore
    let catalog: VoiceCatalog
    let downloader: ModelDownloader
    /// Egne motorer til stemmeprøver, så en prøve ikke forstyrrer en igangværende oplæsning.
    private let sampleEngines: [SpeechEngine]
    private var timer: Timer?
    private var keyMonitor: Any?

    init(settings: SettingsStore, catalog: VoiceCatalog, downloader: ModelDownloader, sampleEngines: [SpeechEngine]) {
        self.settings = settings
        self.catalog = catalog
        self.downloader = downloader
        self.sampleEngines = sampleEngines
    }

    func startPolling() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stopPolling() {
        timer?.invalidate()
        timer = nil
        cancelRecording()
        stopSpeaking()
    }

    private func refresh() {
        let trusted = TextCaptureService.hasPermission
        if trusted != hasPermission { hasPermission = trusted }
        catalog.refresh()
    }

    /// Det, der bliver læst op lige nu ("Hør"-knapper og stemmeprøver), så knappen kan vise "Stop".
    @Published private(set) var playing: String?
    private var playToken = 0

    /// Læser op, eller stopper, hvis det samme allerede bliver læst op.
    private func toggle(_ id: String, text: String, voice: Voice) {
        let wasPlaying = playing == id
        stopSpeaking()
        guard !wasPlaying,
              let engine = sampleEngines.first(where: { $0.engineID == voice.engineID }) else { return }
        playToken += 1
        let token = playToken
        playing = id
        engine.speak(engine.spokenText(text, language: voice.language), voice: voice, rate: settings.rate) { [weak self] event in
            switch event {
            case .finished, .failed:
                Task { @MainActor in
                    guard let self, self.playToken == token else { return }
                    self.playing = nil
                }
            default: break
            }
        }
    }

    func stopSpeaking() {
        playToken += 1
        sampleEngines.forEach { $0.stop() }
        playing = nil
    }

    func playSample(_ voice: Voice, id: String? = nil) {
        toggle(id ?? "sample:\(voice.id)", text: DownloadableVoice.sampleText(forVoiceID: voice.id) ?? voice.language.sampleText, voice: voice)
    }

    /// Læser en af Baymows egne forklaringer op med den valgte danske stemme ("Hør"-knappen). Et tryk mere stopper.
    func speakHelp(_ text: String, id: String = "help") {
        guard let voice = catalog.voice(for: .danish) else { return }
        toggle(id, text: text, voice: voice)
    }

    /// Optager nye taster til en genvej. `apply` gemmer dem, eller returnerer en fejltekst (fx hvis tasterne allerede
    /// bruges af Baymows anden genvej).
    func beginRecording(_ target: ShortcutTarget, apply: @escaping (Shortcut) -> String?) {
        cancelRecording()
        recording = target
        shortcutError = nil
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc
                self.cancelRecording()
                return nil
            }
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            guard !flags.intersection([.command, .option, .control]).isEmpty,
                  let label = event.charactersIgnoringModifiers?.uppercased(), !label.isEmpty else {
                self.shortcutError = (target, "Genvejen skal indeholde ⌘, ⌥ eller ⌃ sammen med en tast.")
                return nil
            }
            let shortcut = Shortcut(keyCode: UInt32(event.keyCode), modifiers: flags.rawValue, keyLabel: label)
            if let error = apply(shortcut) {
                self.shortcutError = (target, error)
                return nil
            }
            self.cancelRecording()
            return nil
        }
    }

    func cancelRecording() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        recording = nil
    }
}

/// Siderne i hovedvinduet: én ting pr. side, hver med sit ikon (designprincip 4).
enum MainPage: String, CaseIterable, Identifiable {
    case start, reading, display, spelling, mail, features, icon, shortcut, buttons, voices, ai, exam
    var id: String { rawValue }

    /// Siderne under "Indstillinger" nederst i sidebjælken (brugerens ønske 23. november 2026).
    static let settingsPages: [MainPage] = [.features, .icon, .shortcut, .buttons, .voices, .ai, .exam]
    /// Siderne øverst i sidebjælken.
    static let mainPages: [MainPage] = allCases.filter { !$0.isSetting }
    var isSetting: Bool { Self.settingsPages.contains(self) }

    /// Siderne øverst i sidebjælken, uden de funktioner, der er slået fra (AP-85).
    static func visibleMainPages(spelling: Bool, mail: Bool, current: MainPage) -> [MainPage] {
        mainPages.filter { page in
            switch page {
            case .spelling: return spelling || current == .spelling
            case .mail: return mail || current == .mail
            default: return true
            }
        }
    }

    /// Fanerne under Indstillinger. "AI og nøgler" vises kun, når noget bruger dem, eller når der er gemt en nøgle.
    /// "Eksamen" vises, når brugeren har valgt den under Funktioner. Den side, man står på, forsvinder aldrig under en.
    static func visibleSettingsPages(ai: Bool, exam: Bool, current: MainPage) -> [MainPage] {
        settingsPages.filter { page in
            switch page {
            case .ai: return ai || current == .ai
            case .exam: return exam || current == .exam
            default: return true
            }
        }
    }

    var title: String {
        switch self {
        case .start: return "Start"
        case .reading: return "Oplæsning"
        case .display: return "Visning"
        case .voices: return "Stemmer"
        case .spelling: return "Stavning"
        case .mail: return "Mail"
        case .ai: return "AI og nøgler"
        case .shortcut: return "Genveje"
        case .buttons: return "Knapper"
        case .exam: return "Eksamen"
        case .features: return "Funktioner"
        case .icon: return "Ikon"
        }
    }

    var symbol: String {
        switch self {
        case .start: return "house.fill"
        case .reading: return "speaker.wave.2.fill"
        case .display: return "eye.fill"
        case .voices: return "person.wave.2.fill"
        case .spelling: return "textformat.abc.dottedunderline"
        case .mail: return "envelope.fill"
        case .ai: return "sparkles"
        case .shortcut: return "keyboard.fill"
        case .buttons: return "hand.tap.fill"
        case .exam: return "graduationcap.fill"
        case .features: return "square.grid.2x2.fill"
        case .icon: return "paintpalette.fill"
        }
    }

    var color: Color {
        switch self {
        case .start: return .blue
        case .reading: return .orange
        case .display: return .purple
        case .voices: return .green
        case .spelling: return .teal
        case .mail: return .indigo
        case .ai: return .pink
        case .shortcut: return .gray
        case .buttons: return .mint
        case .exam: return .red
        case .features: return .cyan
        case .icon: return .brown
        }
    }

    /// Én kort sætning under overskriften.
    var subtitle: String {
        switch self {
        case .start: return "Markér tekst, og få den læst op."
        case .reading: return "Hvor hurtigt og på hvilket sprog."
        case .display: return "Se ordet, der bliver læst."
        case .voices: return "Vælg, hvem der læser for dig."
        case .spelling: return "Få rettet det, du selv skriver."
        case .mail: return "Få et forslag til svar på en mail."
        case .ai: return "Nøgler, firmaer og forbrug."
        case .shortcut: return "Tasterne, der starter Baymow."
        case .buttons: return "Knapper på skærmen i stedet for tasterne."
        case .exam: return "Ingen AI og intet internet."
        case .features: return "Slå til og fra, lige som du vil."
        case .icon: return "Vælg, hvordan Baymow ser ud."
        }
    }

    /// Det, "Hør"-knappen læser op. Almindeligt dansk uden forkortelser.
    @MainActor
    func explanation(shortcut: Shortcut, spelling: SpellingSettings, mail: MailReplySettings? = nil,
                     controls: ActionBarSettings? = nil) -> String {
        switch self {
        case .start:
            // Følger brugerens opsætning: knapper, taster eller begge (AP-77).
            let keys = controls?.keysActive ?? true
            let buttons = controls?.isEnabled ?? false
            var find = ""
            if buttons, let style = controls?.style {
                switch style {
                case .hover: find = "Baymows knapper kommer frem, når du holder musen over Baymow logoet. "
                case .edge: find = "Baymows knapper kommer frem, når du holder musen over fanen i kanten af skærmen. "
                case .dot: find = "Baymows knapper kommer frem, når du klikker på Baymow logoet. "
                case .floating: find = "Baymows knapper står fremme på skærmen. "
                }
            }
            func press(_ button: String, _ shortcut: Shortcut) -> String {
                switch (buttons, keys) {
                case (true, true): return "tryk på \(button) på knapperne, eller tryk på \(shortcut.spokenKeys) på samme tid"
                case (true, false): return "tryk på \(button) på knapperne"
                default: return "tryk på \(shortcut.spokenKeys) på samme tid"
                }
            }
            let read = find + "Markér en tekst i et hvilket som helst program. Så \(press("Læs op", shortcut)). Så læser Baymow teksten højt for dig."
            guard spelling.isEnabled else { return read }
            return read + " Vil du have rettet din egen tekst, så markér den, og \(press("Ret stavning", spelling.shortcut))."
        case .reading:
            return "Her vælger du stemme, og hvor hurtigt der bliver læst. Skildpadden er langsomt, og haren er hurtigt. Du kan også vælge sproget. Står den på automatisk, finder Baymow selv ud af, om teksten er dansk eller engelsk. Slår du tekst fra skærmen til, kan du trække en firkant om tekst, du ikke kan markere, for eksempel i et billede, og få den læst op. Slår du skrivehjælp til, kan du høre den sætning, du lige har skrevet, uden at markere den."
        case .display:
            return "Baymow kan vise dig, hvilket ord der bliver læst lige nu. Enten i et vindue med stor skrift, eller med et gult felt direkte i teksten. Du kan slå dem til og fra hver for sig."
        case .voices:
            return "Her vælger du en stemme til hvert sprog. Tryk på afspil for at høre en stemme. Tryk på vælg for at bruge den. Vi anbefaler Sara. Vil du have flere stemmer, så tryk på Åbn ved Flere stemmer. Så kan du vælge dem på Baymows hjemmeside."
        case .spelling:
            return "Stavehjælpen retter den tekst, du selv har skrevet. Markér teksten, og tryk på \(spelling.shortcut.spokenKeys) på samme tid. Baymow viser rettelserne med farver. Grøn er rettet. Orange skal du selv tjekke. Tryk på et ord for at vælge det og høre det. Tryk til sidst på Brug rettelsen." + (spelling.cloudEnabled ? " Du har slået bedre hjælp via internet til, så teksten bliver sendt til \(spelling.cloudProvider.title)." : " Din tekst bliver på din Mac.")
        case .mail:
            let keys = (mail?.shortcut ?? MailReplySettings.standardShortcut).spokenKeys
            return "Mail svar skriver et forslag til et svar på en mail. Tryk på Svar i Apple Mail, og skriv nogle stikord øverst. Tryk så på \(keys) med markøren lige efter stikordene. Baymow sender stikordene og mailtråden til \((mail?.provider ?? .openai).title) og sætter svaret ind i stedet for stikordene. Står der noget i firkantede klammer, skal du selv udfylde det. Læs altid svaret igennem, før du sender det. Med sparring kan du stille spørgsmål til den mail, du har åben, for eksempel hvad afsenderen vil, eller hvad du bør svare."
        case .ai:
            return "Her gemmer du dine nøgler til ChatGPT og Claude. Du vælger, hvilket firma stavning og mail bruger, og du kan se, hvad det har kostet. Prisen er et skøn. Den præcise regning står hos firmaerne."
        case .shortcut:
            return "En genvej er de taster, du trykker på samtidig. Den ene får den markerede tekst læst op. Er der flere, hører de til de andre dele, du har slået til. Du kan skifte til andre taster, hvis du vil."
        case .buttons:
            return "Her kan du få knapper på skærmen, så du kan bruge Baymow med musen. Et lille Baymow logo står på skærmen. Hold musen over det, så kommer knapperne frem. Du kan også vælge, at knapperne skal stå fast i siden af skærmen, altid være synlige eller komme frem, når du klikker. Vælg selv, hvilke knapper du vil have. Bruger du kun knapperne, kan du slå tasterne fra."
        case .exam:
            return "Eksamenstilstand spærrer al kunstig intelligens og alt internet i Baymow. Oplæsning, tekst fra skærmen, skrivehjælp og Macens almindelige stavekontrol virker stadig. Vil du bruge en bestemt funktion under eksamen, kan du tillade den her. Alt andet er spærret. Spørg altid din skole, hvad du må bruge til prøven."
        case .features:
            return "Her vælger du, hvad Baymow skal kunne. Slå hver del til eller fra, lige som du vil. Oplæsning er altid slået til. Er du i tvivl, så tryk på et eksempel: skole, studie, arbejde eller bare læse op. Så slår Baymow det til, som mange bruger, og du kan rette til bagefter."
        case .icon:
            return "Her vælger du Baymows ikon. Gåsen er Baymows logo og er standard. Den store gås er hele gåsen med hoved og hals. Det diskrete ikon falder i ét med dine andre programmer. Ikonet skifter med det samme øverst på skærmen, i rækken med programmer og på Baymows knapper."
        }
    }
}

struct MainView: View {
    @ObservedObject var model: MainWindowModel
    @ObservedObject var settings: SettingsStore
    @ObservedObject var catalog: VoiceCatalog
    @ObservedObject var downloader: ModelDownloader
    @ObservedObject var spelling: SpellingSettings
    @ObservedObject var ai: AIServices
    @ObservedObject var mail: MailReplySettings
    @ObservedObject var screenText: ScreenTextSettings
    @ObservedObject var controls: ActionBarSettings
    @ObservedObject var writing: WritingHelpSettings
    @ObservedObject var exam: ExamModeSettings
    /// Sat af AppShell, hvis den valgte genvej ikke kunne registreres.
    let shortcutRegistrationFailed: Bool
    /// Siden Funktioner (AP-85). Nil i værktøjer, der ikke viser den.
    var purposes: PurposeSettings? = nil

    var body: some View {
        NavigationSplitView {
            MainSidebar(model: model, pages: sidebarPages, settingsPages: settingsPages(current: nil),
                        needsAttention: needsAttention)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 240)
        } detail: {
            VStack(alignment: .leading, spacing: 0) {
                if model.page.isSetting {
                    SettingsTabs(model: model, pages: settingsPages(current: model.page))
                        .padding(.horizontal, 28)
                        .padding(.top, 18)
                }
                PageHeader(page: model.page, isPlaying: model.playing == "help:\(model.page.rawValue)", onListen: {
                    model.speakHelp(model.page.explanation(shortcut: settings.shortcut, spelling: spelling, mail: mail,
                                                           controls: controls),
                                    id: "help:\(model.page.rawValue)")
                })
                    .padding(.horizontal, 28)
                    .padding(.top, 24)
                    .padding(.bottom, 8)
                Form { pageContent }
                    .formStyle(.grouped)
            }
        }
        .frame(minWidth: 720, minHeight: 560)
        .onAppear { model.startPolling() }
        .onDisappear { model.stopPolling() }
    }

    /// Siderne i sidebjælken (AP-85): Stavning og Mail står der kun, når de er slået til – eller mens man står på dem,
    /// så siden ikke forsvinder under en, der lige har slået funktionen fra.
    private var sidebarPages: [MainPage] {
        MainPage.visibleMainPages(spelling: spelling.isEnabled, mail: mail.isEnabled || mail.sparringEnabled,
                                  current: model.page)
    }

    private func settingsPages(current: MainPage?) -> [MainPage] {
        MainPage.visibleSettingsPages(
            ai: mail.isEnabled || mail.sparringEnabled || spelling.cloudEnabled
                || !ai.savedKeys.isEmpty,
            exam: purposes?.offersExam(examIsOn: exam.isOn) ?? true,
            current: current ?? .start)
    }

    /// Knapperne, der kan vælges: kun funktioner, der er slået til.
    private var availableButtons: Set<ActionBarButton> {
        var buttons: Set<ActionBarButton> = [.read]
        if screenText.isEnabled { buttons.insert(.screenText) }
        if writing.isEnabled { buttons.insert(.writing) }
        if spelling.isEnabled { buttons.insert(.spelling) }
        if mail.isEnabled { buttons.insert(.mailReply) }
        if mail.sparringEnabled { buttons.insert(.sparring) }
        return buttons
    }

    private func needsAttention(_ page: MainPage) -> Bool {
        switch page {
        case .start: return !model.hasPermission
        case .voices: return VoiceLibrary.needsMainVoiceGuide(installed: catalog.voices)
        case .shortcut: return shortcutRegistrationFailed
        case .spelling: return spelling.isEnabled && spelling.shortcutFailed
        case .mail: return (mail.isEnabled && mail.shortcutFailed) || (mail.sparringEnabled && mail.sparringShortcutFailed)
            || ((mail.isEnabled || mail.sparringEnabled) && !ai.savedKeys.contains(mail.provider))
        case .ai: return (spelling.cloudEnabled && !ai.savedKeys.contains(spelling.cloudProvider))
            || ((mail.isEnabled || mail.sparringEnabled) && !ai.savedKeys.contains(mail.provider))
        case .reading: return (screenText.isEnabled && (!screenText.hasPermission || screenText.shortcutFailed))
            || (writing.isEnabled && writing.shortcutFailed)
        case .display: return false
        case .buttons: return false
        case .exam: return false
        case .features, .icon: return false
        }
    }

    @ViewBuilder private var pageContent: some View {
        switch model.page {
        case .start: startPage
        case .reading: readingPage
        case .display: displayPage
        case .voices: voicesPage
        case .spelling: SpellingSettingsPage(settings: spelling, speak: { model.speakHelp($0) }, openAIPage: { model.page = .ai })
        case .mail: MailSettingsPage(settings: mail, ai: ai, openAIPage: { model.page = .ai })
        case .ai: AISettingsPage(ai: ai, spelling: spelling, mail: mail)
        case .shortcut: shortcutPage
        case .buttons:
            ActionBarSettingsPage(controls: controls, available: availableButtons, openShortcuts: { model.page = .shortcut },
                                  openFeatures: { model.page = .features })
        case .exam: ExamModeSettingsPage(exam: exam, offers: { purposes?.offersException(for: $0) ?? true })
        case .features: if let purposes { FeaturesPage(purposes: purposes) }
        case .icon: AppIconPage()
        }
    }

    // MARK: Start

    @ViewBuilder private var startPage: some View {
        if exam.isOn {
            Section { ExamModeBanner(exam: exam) { model.page = .exam } }
        }
        Section {
            HStack(spacing: 14) {
                Image(systemName: model.hasPermission ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(model.hasPermission ? .green : .orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.hasPermission ? "Klar til at læse" : "Baymow skal have lov")
                        .font(.title3.weight(.semibold))
                    Text(model.hasPermission ? "Baymow kan se den tekst, du markerer." : "Uden lov kan Baymow ikke se din tekst.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !model.hasPermission {
                    Button {
                        TextCaptureService.requestPermission()
                        TextCaptureService.openAccessibilitySettings()
                    } label: {
                        Label("Giv lov", systemImage: "lock.open.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .help("Slå Baymow til under Anonymitet & sikkerhed → Tilgængelighed. Teksten bliver på din Mac.")
                }
            }
            .padding(.vertical, 6)
        }

        // Startsiden følger opsætningen (AP-77): knapperne får en vejledning, og hvert trin viser knappen og/eller
        // tasterne – kun det, der er slået til.
        if controls.isEnabled { buttonsGuide }

        let several = spelling.isEnabled || mail.isEnabled || screenText.isEnabled || writing.isEnabled || mail.sparringEnabled || controls.isEnabled
        Section(several ? "Læs op" : "Sådan gør du") {
            HStack(alignment: .top, spacing: 0) {
                HowToStep(number: 1, title: "Markér") { symbol("character.cursor.ibeam", .blue) }
                arrow
                HowToStep(number: 2, title: "Tryk") { trigger(.read, keys: settings.shortcut) }
                arrow
                HowToStep(number: 3, title: "Lyt") { symbol("speaker.wave.3.fill", .blue) }
            }
            .padding(.vertical, 10)
        }

        if writing.isEnabled {
            Section("Hør det, du har skrevet") {
                HStack(alignment: .top, spacing: 0) {
                    HowToStep(number: 1, title: "Skriv") { symbol("pencil.line", .green) }
                    arrow
                    HowToStep(number: 2, title: "Tryk") { trigger(.writing, keys: writing.shortcut) }
                    arrow
                    HowToStep(number: 3, title: "Lyt") { symbol("speaker.wave.3.fill", .green) }
                }
                .padding(.vertical, 10)
            }
        }

        if screenText.isEnabled {
            Section("Læs tekst fra skærmen") {
                HStack(alignment: .top, spacing: 0) {
                    HowToStep(number: 1, title: "Tryk") { trigger(.screenText, keys: screenText.shortcut) }
                    arrow
                    HowToStep(number: 2, title: "Træk") { symbol("rectangle.dashed", .cyan) }
                    arrow
                    HowToStep(number: 3, title: "Lyt") { symbol("speaker.wave.3.fill", .cyan) }
                }
                .padding(.vertical, 10)
            }
        }

        if spelling.isEnabled {
            Section("Ret din egen tekst") {
                HStack(alignment: .top, spacing: 0) {
                    HowToStep(number: 1, title: "Markér") { symbol("character.cursor.ibeam", .teal) }
                    arrow
                    HowToStep(number: 2, title: "Tryk") { trigger(.spelling, keys: spelling.shortcut) }
                    arrow
                    HowToStep(number: 3, title: "Ret") { symbol("textformat.abc.dottedunderline", .teal) }
                }
                .padding(.vertical, 10)
            }
        }

        if mail.isEnabled {
            Section("Svar på en mail") {
                HStack(alignment: .top, spacing: 0) {
                    HowToStep(number: 1, title: "Stikord") { symbol("list.bullet", .indigo) }
                    arrow
                    HowToStep(number: 2, title: "Tryk") { trigger(.mailReply, keys: mail.shortcut) }
                    arrow
                    HowToStep(number: 3, title: "Svar") { symbol("envelope.fill", .indigo) }
                }
                .padding(.vertical, 10)
            }
        }

        if mail.sparringEnabled {
            Section("Spørg om en mail") {
                HStack(alignment: .top, spacing: 0) {
                    HowToStep(number: 1, title: "Åbn mailen") { symbol("envelope.open.fill", .indigo) }
                    arrow
                    HowToStep(number: 2, title: "Tryk") { trigger(.sparring, keys: mail.sparringShortcut) }
                    arrow
                    HowToStep(number: 3, title: "Spørg") { symbol("questionmark.bubble.fill", .indigo) }
                }
                .padding(.vertical, 10)
            }
        }

        if VoiceLibrary.needsMainVoiceGuide(installed: catalog.voices) {
            Section {
                HStack(spacing: 12) {
                    IconTile(symbol: "arrow.down", color: .green, size: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hent den gode danske stemme").font(.headline)
                        Text("Sara (forbedret) er gratis.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { model.page = .voices } label: { Label("Vis mig", systemImage: "arrow.right") }
                        .controlSize(.large)
                }
                .padding(.vertical, 4)
            }
        }

        // Åbn ved opstart (AP-82). Slået fra som standard; macOS husker valget.
        LaunchAtLoginSection()

        // Selvstændig knap nederst på siden (brugerens ønske), uden for boksene.
        Section {} footer: {
            HStack {
                Spacer()
                Button { model.page = .features } label: { Label("Vælg funktioner", systemImage: "square.grid.2x2") }
                    .controlSize(.large)
                    .help("Åbner Indstillinger → Funktioner")
                Button { model.page = .buttons } label: { Label("Skift knapper", systemImage: "hand.tap") }
                    .controlSize(.large)
                    .help("Åbner Indstillinger → Knapper")
                Button { model.page = .shortcut } label: { Label("Skift genveje", systemImage: "keyboard") }
                    .controlSize(.large)
                    .help("Åbner Indstillinger → Genveje")
            }
        }
    }

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name).font(.system(size: 30, weight: .medium)).foregroundStyle(color)
    }

    /// Er knappen på bjælken?
    private func buttonShown(_ button: ActionBarButton) -> Bool {
        controls.isEnabled && controls.visibleButtons(available: availableButtons).contains(button)
    }

    /// Det, man trykker på: knappen, tasterne eller begge – efter opsætningen.
    @ViewBuilder private func trigger(_ button: ActionBarButton, keys: Shortcut) -> some View {
        let showButton = buttonShown(button)
        let showKeys = controls.keysActive
        HStack(spacing: 6) {
            if showButton {
                IconTile(symbol: button.symbol, color: button.color, size: showKeys ? 30 : 34)
                    .help("Knappen \(button.title)")
            }
            if showButton && showKeys { Text("eller").font(.callout).foregroundStyle(.secondary).fixedSize() }
            if showKeys { KeyCaps(shortcut: keys, size: showButton ? 22 : 30) }
            if !showButton && !showKeys {
                Button { model.page = .buttons } label: { Label("Slå knappen til", systemImage: "hand.tap") }
            }
        }
    }

    /// Vejledning til knapperne i den måde, brugeren har valgt.
    private var buttonsGuide: some View {
        Section("Knapper på skærmen") {
            HStack(alignment: .top, spacing: 0) {
                switch controls.style {
                case .hover, .dot:
                    HowToStep(number: 1, title: "Find logoet") { BaymowMark(size: 38) }
                    arrow
                    HowToStep(number: 2, title: controls.style == .dot ? "Klik på det" : "Hold musen over") {
                        symbol(controls.style == .dot ? "cursorarrow.click.2" : "cursorarrow.rays", .blue)
                    }
                case .edge:
                    HowToStep(number: 1, title: "Find fanen") { ActionBarEdgeTab(onLeft: !controls.edgeOnRight).scaleEffect(0.8) }
                    arrow
                    HowToStep(number: 2, title: "Hold musen over") { symbol("cursorarrow.rays", .blue) }
                case .floating:
                    HowToStep(number: 1, title: "Find knapperne") { BaymowMark(size: 38) }
                }
                arrow
                HowToStep(number: controls.style == .floating ? 2 : 3, title: "Tryk på en knap") {
                    ActionBarView(buttons: Array(controls.visibleButtons(available: availableButtons).prefix(3)),
                                  vertical: false, showLabels: false, size: .small, showMark: false)
                        .allowsHitTesting(false)
                }
            }
            .padding(.vertical, 10)
            Label(buttonsWhere, systemImage: "info.circle").foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var buttonsWhere: String {
        switch controls.style {
        case .hover: return "Logoet står på skærmen, først øverst til højre. Træk det derhen, hvor du vil have det."
        case .dot: return "Logoet står på skærmen, først øverst til højre. Klik igen for at skjule knapperne."
        case .edge: return "Fanen sidder i \(controls.edgeOnRight ? "højre" : "venstre") side af skærmen. Træk den op eller ned, eller over i den anden side."
        case .floating: return "Knapperne står fremme hele tiden. Træk i logoet for at flytte dem."
        }
    }

    private var arrow: some View {
        Image(systemName: "arrow.right").font(.system(size: 18, weight: .semibold)).foregroundStyle(.tertiary)
            .frame(maxHeight: 60).accessibilityHidden(true)
    }

    // MARK: Oplæsning

    @ViewBuilder private var readingPage: some View {
        // Hastighed og sprog står altid øverst (brugerens ønske 30. november 2026); resten under.
        Section {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Hastighed", systemImage: "gauge.with.dots.needle.50percent").font(.headline)
                    Spacer()
                    Text(rateLabel(settings.rate))
                        .font(.system(size: 22, weight: .semibold, design: .rounded).monospacedDigit())
                        .accessibilityLabel("Hastighed \(String(format: "%.1f", settings.rate))")
                }
                HStack(spacing: 12) {
                    Image(systemName: "tortoise.fill").font(.system(size: 20)).foregroundStyle(.secondary)
                        .help("Langsomt").accessibilityHidden(true)
                    Slider(value: $settings.rate, in: SettingsStore.rateRange, step: 0.1) { Text("Hastighed") }
                        .labelsHidden()
                    Image(systemName: "hare.fill").font(.system(size: 20)).foregroundStyle(.secondary)
                        .help("Hurtigt").accessibilityHidden(true)
                    Button {
                        if let voice = catalog.voice(for: .danish) { model.playSample(voice, id: "rate") }
                    } label: {
                        Image(systemName: model.playing == "rate" ? "stop.circle.fill" : "play.circle.fill").font(.system(size: 26))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)
                    .help(model.playing == "rate" ? "Stop" : "Hør hastigheden")
                    .accessibilityLabel(model.playing == "rate" ? "Stop" : "Hør hastigheden")
                }
                HStack(spacing: 8) {
                    ForEach([1.0, 1.5, 2.0, 2.5, 3.0], id: \.self) { preset in
                        let chosen = abs(settings.rate - preset) < 0.05
                        Button(rateLabel(preset)) { settings.rate = preset }
                            .buttonStyle(ChipStyle(chosen: chosen))
                            .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
            }
            .padding(.vertical, 6)
        }

        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label("Sprog", systemImage: "character.bubble.fill").font(.headline)
                Picker("Sprog", selection: $settings.forcedLanguage) {
                    Text("🌐 Automatisk").tag(Language?.none)
                    ForEach(Language.allCases) { Text($0.flagAndName).tag(Language?.some($0)) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .help("Automatisk: Baymow hører selv, om teksten er dansk eller engelsk.")
            }
            .padding(.vertical, 6)
            if settings.forcedLanguage == nil {
                Picker(selection: $settings.preferredLanguage) {
                    ForEach(Language.allCases) { Text($0.flagAndName).tag($0) }
                } label: {
                    Label("Hvis Baymow er i tvivl", systemImage: "questionmark.circle")
                }
                .help("Bruges, når teksten er for kort til at sproget kan genkendes sikkert.")
            }
        }

        Section {
            HStack(spacing: 12) {
                IconTile(symbol: MainPage.voices.symbol, color: MainPage.voices.color, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Stemme").font(.headline)
                    Text(catalog.voice(for: .danish).map { "Dansk: \($0.name)" } ?? "Ingen dansk stemme valgt")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.page = .voices } label: { Label("Vælg stemme", systemImage: "arrow.right") }
                    .controlSize(.large)
                    .help("Åbner Indstillinger → Stemmer")
            }
            .padding(.vertical, 4)
        }

        Section {
            OptionRow(symbol: "text.viewfinder", color: .cyan, title: "Læs tekst fra skærmen",
                      subtitle: "Tekst, du ikke kan markere: billeder, indscannede sider, knapper.",
                      help: "Tryk \(screenText.shortcut.displayString), og træk en firkant om teksten. Macen genkender teksten, og Baymow læser den op. Intet sendes væk.",
                      isOn: $screenText.isEnabled)
            if screenText.isEnabled {
                HStack(spacing: 10) {
                    Image(systemName: "keyboard").foregroundStyle(.secondary).frame(width: 20)
                    Text("Tryk")
                    KeyCaps(shortcut: screenText.shortcut, size: 26)
                    Text("og træk en firkant om teksten").foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                if screenText.hasPermission {
                    Label("Baymow har lov til at se skærmen. Teksten bliver på din Mac.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    HStack {
                        Label("Baymow skal have lov til at se skærmen (Skærmoptagelse).", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Spacer()
                        Button { ScreenCapture.requestPermission() } label: { Label("Giv lov", systemImage: "lock.open.fill") }
                            .help("Åbner Systemindstillinger → Anonymitet & sikkerhed → Skærm- og systemlydoptagelse. Slå Baymow til.")
                    }
                    Text("Står Baymow ikke på listen, så tryk + under listen, og vælg Baymow i Programmer. Slå kontakten til, og start Baymow igen.")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if screenText.shortcutFailed {
                    Label("Tasterne \(screenText.shortcut.displayString) bruges af et andet program.",
                          systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
        }
        .onAppear { screenText.refreshPermission() }

        Section {
            OptionRow(symbol: "pencil.line", color: .green, title: "Skrivehjælp: hør det, du har skrevet",
                      subtitle: "Læser sætningen lige før markøren. Du skal ikke markere noget.",
                      help: "Skriv en sætning, og tryk \(writing.shortcut.displayString). Baymow læser den sætning højt, der står lige før markøren. Når du hører din tekst, er det lettere at høre, om et ord mangler eller er stavet forkert. Har du markeret noget, læses det markerede. Teksten bliver på din Mac.",
                      isOn: $writing.isEnabled)
            if writing.isEnabled {
                HStack(spacing: 10) {
                    Image(systemName: "keyboard").foregroundStyle(.secondary).frame(width: 20)
                    Text("Skriv, og tryk")
                    KeyCaps(shortcut: writing.shortcut, size: 26)
                    Text("med markøren lige efter sætningen").foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                if writing.shortcutFailed {
                    Label("Tasterne \(writing.shortcut.displayString) bruges af et andet program.",
                          systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            screenText.refreshPermission()
        }
    }

    @AppStorage(PlayerAutoClose.key) private var closePlayerWhenDone = true

    // MARK: Visning

    @ViewBuilder private var displayPage: some View {
        Section {
            OptionRow(symbol: "macwindow", color: .purple, title: "Vindue med teksten",
                      subtitle: "Stor skrift. Ordet bliver gult.",
                      help: "Under oplæsningen viser et vindue teksten med stor skrift, og ordet, der læses lige nu, bliver gult. Med stemmer, der kun melder hele sætninger, fremhæves sætningen. Kan også slås til og fra med knappen i afspilleren.",
                      isOn: $settings.showReadingWindow)
            OptionRow(symbol: "highlighter", color: .yellow, title: "Gult felt i teksten",
                      subtitle: "Der, hvor du har markeret.",
                      help: "Et gennemsigtigt gult felt følger ordet, der læses, i det program, du læser i. Virker i fx Noter, TextEdit, Safari og Mail. I Chrome, Word og Claude-appen kan det ikke lade sig gøre – brug vinduet dér.",
                      isOn: $settings.highlightInPlace)
            OptionRow(symbol: "rectangle.badge.xmark", color: .orange, title: "Luk afspilleren, når den er færdig",
                      subtitle: "Den forsvinder, når teksten er læst.",
                      help: "Når Baymow har læst hele teksten, forsvinder den lille afspiller med knapperne af sig selv. Slå fra, hvis du vil have den stående, så du kan starte forfra.",
                      isOn: $closePlayerWhenDone)
        }
        Section {
            AppSupportRow(symbol: "checkmark.circle.fill", color: .green, apps: "Noter · TextEdit · Safari · Mail",
                          help: "Her virker det gule felt i teksten.")
            AppSupportRow(symbol: "xmark.circle.fill", color: .secondary, apps: "Chrome · Word · Claude",
                          help: "Her kan det gule felt ikke vises. Brug vinduet med teksten.")
        } header: {
            Label("Gult felt i teksten virker i", systemImage: "highlighter")
        }
    }

    // MARK: Stemmer

    @ViewBuilder private var voicesPage: some View {
        if let offer = model.voiceOffer {
            Section { VoiceOfferCard(offer: offer, model: model, downloader: downloader) }
        }
        ForEach(Language.allCases) { language in
            Section {
                if language == .danish, VoiceLibrary.needsMainVoiceGuide(installed: catalog.voices) {
                    MainVoiceGuide()
                }
                let rows = VoiceLibrary.rows(for: language, installed: catalog.voices, downloadable: DownloadableVoice.catalog,
                                             isDownloaded: { id in downloader.store.isInstalled(id) },
                                             chosenID: catalog.voice(for: language)?.id)
                if rows.isEmpty {
                    Label("Ingen stemmer endnu", systemImage: "exclamationmark.circle").foregroundStyle(.secondary)
                }
                ForEach(rows) { row in
                    VoiceRowView(row: row, model: model, settings: settings, downloader: downloader)
                }
            } header: {
                Text(language.flagAndName).font(.title3.weight(.semibold)).foregroundStyle(.primary)
            }
        }

        Section {
            HStack(spacing: 12) {
                IconTile(symbol: "plus", color: .gray, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Flere stemmer").font(.headline)
                    Text("Vælg dem på baymow.com.").foregroundStyle(.secondary)
                }
                Spacer()
                Link(destination: VoiceLink.website) { Label("Åbn", systemImage: "globe") }
                    .buttonStyle(.bordered)
                    .help("Åbner hjemmesiden i din browser. Tryk Tilføj til Baymow ved en stemme, så kommer den her.")
            }
            HStack(spacing: 12) {
                IconTile(symbol: "desktopcomputer", color: .gray, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Macens egne stemmer").font(.headline)
                    Text("Hentes i Systemindstillinger.").foregroundStyle(.secondary)
                }
                Spacer()
                Button { VoiceLibrary.openVoiceSettings() } label: { Label("Åbn", systemImage: "gearshape") }
                    .help("Flere systemstemmer hentes i \(VoiceLibrary.voiceSettingsPath). De dukker op her, så snart de er hentet.")
            }
            Label("Stemmerne virker uden internet.", systemImage: "wifi.slash")
                .font(.callout).foregroundStyle(.secondary)
                .help("Baymow bruger kun nettet, når du selv trykker Tilføj.")
        }
    }

    // MARK: Genvej

    @ViewBuilder private var shortcutPage: some View {
        // Tasterne til eller fra (AP-77). Kun muligt, når knapperne er slået til – ellers kan Baymow ikke bruges.
        Section {
            OptionRow(symbol: "keyboard.fill", color: .gray, title: "Brug tasterne",
                      subtitle: controls.isEnabled ? "Slå fra, hvis du kun vil bruge knapperne på skærmen."
                                                   : "Tasterne kan kun slås fra, når knapperne på skærmen er slået til.",
                      help: "Når tasterne er slået fra, gør genvejene ingenting. Du bruger så knapperne på skærmen.",
                      isOn: Binding(get: { controls.keysActive }, set: { controls.keysEnabled = $0 }))
                .disabled(!controls.isEnabled)
            if !controls.isEnabled {
                Button { model.page = .buttons } label: { Label("Gå til Knapper", systemImage: "hand.tap") }
            }
        }
        // Er tasterne slået fra, skjules resten – som på de andre sider.
        if controls.keysActive { shortcutEditors }
    }

    @ViewBuilder private var shortcutEditors: some View {
        Section {
            shortcutEditor(.read, title: "Læs op", symbol: "speaker.wave.2.fill", color: .blue,
                           shortcut: settings.shortcut, failed: shortcutRegistrationFailed) { new in
                if let taken = taken(new, except: .read) { return taken }
                settings.shortcut = new
                return nil
            }
        }
        // Kun genveje til det, der er slået til (AP-87). Resten vælges under Indstillinger → Funktioner.
        if writing.isEnabled {
            Section {
                shortcutEditor(.writing, title: "Det, jeg skrev", symbol: "pencil.line", color: .green,
                               shortcut: writing.shortcut, failed: writing.shortcutFailed) { new in
                    if let taken = taken(new, except: .writing) { return taken }
                    writing.shortcut = new
                    return nil
                }
            }
        }
        if screenText.isEnabled {
            Section {
                shortcutEditor(.screenText, title: "Tekst fra skærmen", symbol: "text.viewfinder", color: .cyan,
                               shortcut: screenText.shortcut, failed: screenText.shortcutFailed) { new in
                    if let taken = taken(new, except: .screenText) { return taken }
                    screenText.shortcut = new
                    return nil
                }
            }
        }
        if spelling.isEnabled {
            Section {
                shortcutEditor(.spelling, title: "Ret stavning", symbol: "textformat.abc.dottedunderline", color: .teal,
                               shortcut: spelling.shortcut, failed: spelling.shortcutFailed) { new in
                    if let taken = taken(new, except: .spelling) { return taken }
                    spelling.shortcut = new
                    return nil
                }
            }
        }
        if mail.isEnabled {
            Section {
                shortcutEditor(.mail, title: "Svar på mail", symbol: "envelope.fill", color: .indigo,
                               shortcut: mail.shortcut, failed: mail.shortcutFailed) { new in
                    if let taken = taken(new, except: .mail) { return taken }
                    mail.shortcut = new
                    return nil
                }
            }
        }
        if mail.sparringEnabled {
            Section {
                shortcutEditor(.sparring, title: "Sparring om mail", symbol: "bubble.left.and.text.bubble.right.fill", color: .indigo,
                               shortcut: mail.sparringShortcut, failed: mail.sparringShortcutFailed) { new in
                    if let taken = taken(new, except: .sparring) { return taken }
                    mail.sparringShortcut = new
                    return nil
                }
            }
        }
    }

    /// Bruges tasterne allerede af en af Baymows andre genveje?
    private func taken(_ shortcut: Shortcut, except target: MainWindowModel.ShortcutTarget) -> String? {
        // Er funktionen slået fra, nævnes den ikke ved navn.
        let free = "De taster er optaget i Baymow. Vælg nogle andre."
        if target != .read, shortcut == settings.shortcut { return "De taster bruges allerede til at læse op." }
        if target != .spelling, shortcut == spelling.shortcut { return spelling.isEnabled ? "De taster bruges allerede til at rette stavning." : free }
        if target != .mail, shortcut == mail.shortcut { return mail.isEnabled ? "De taster bruges allerede til mail-svar." : free }
        if target != .sparring, shortcut == mail.sparringShortcut { return mail.sparringEnabled ? "De taster bruges allerede til sparring om mail." : free }
        if target != .writing, shortcut == writing.shortcut { return writing.isEnabled ? "De taster bruges allerede til skrivehjælpen." : free }
        if target != .screenText, shortcut == screenText.shortcut { return screenText.isEnabled ? "De taster bruges allerede til tekst fra skærmen." : free }
        return nil
    }

    /// Én genvej: hvad den gør, tasterne, og "Skift genvej".
    private func shortcutEditor(_ target: MainWindowModel.ShortcutTarget, title: String, symbol: String, color: Color,
                                shortcut: Shortcut, failed: Bool,
                                apply: @escaping (Shortcut) -> String?) -> some View {
        let recording = model.recording == target
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IconTile(symbol: symbol, color: color, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(shortcut.spokenKeys).foregroundStyle(.secondary)
                }
                Spacer()
                if recording {
                    Label("Tryk de nye taster nu", systemImage: "keyboard.badge.ellipsis")
                        .font(.headline).foregroundStyle(Color.accentColor)
                } else {
                    KeyCaps(shortcut: shortcut, size: 34)
                }
            }
            HStack {
                Spacer()
                if recording {
                    Button { model.cancelRecording() } label: { Label("Fortryd", systemImage: "xmark") }
                        .controlSize(.large)
                        .keyboardShortcut(.cancelAction)
                } else {
                    Button { model.beginRecording(target, apply: apply) } label: { Label("Skift genvej", systemImage: "pencil") }
                        .controlSize(.large)
                        .help("Tryk, og tryk så de nye taster. Esc fortryder.")
                }
            }
            if let error = model.shortcutError, error.target == target {
                Label(error.text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if failed {
                Label("Genvejen virker ikke. Et andet program bruger den måske. Vælg en anden.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 8)
    }
}

/// Sidebjælken: siderne med farvede ikoner. Et orange mærke viser, hvor noget mangler.
struct MainSidebar: View {
    @ObservedObject var model: MainWindowModel
    var pages: [MainPage] = MainPage.mainPages
    var settingsPages: [MainPage] = MainPage.settingsPages
    let needsAttention: (MainPage) -> Bool

    var body: some View {
        List(pages, selection: Binding(get: { model.page.isSetting ? nil : model.page },
                                                    set: { if let page = $0 { model.page = page } })) { page in
            HStack(spacing: 10) {
                IconTile(symbol: page.symbol, color: page.color, size: 26)
                Text(page.title).font(.system(size: 15))
                Spacer(minLength: 0)
                if needsAttention(page) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                        .accessibilityLabel("Mangler noget")
                }
            }
            .padding(.vertical, 3)
            .tag(page)
        }
        .listStyle(.sidebar)
        // "Indstillinger" står fast nederst.
        .safeAreaInset(edge: .bottom) { settingsButton }
    }

    private var settingsButton: some View {
        let chosen = model.page.isSetting
        let attention = settingsPages.contains(where: needsAttention)
        return Button {
            model.page = settingsPages.contains(model.lastSettingsPage) ? model.lastSettingsPage : .features
        } label: {
            HStack(spacing: 10) {
                IconTile(symbol: "gearshape.fill", color: .gray, size: 26)
                Text("Indstillinger").font(.system(size: 15))
                Spacer(minLength: 0)
                if attention {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                        .accessibilityLabel("Mangler noget")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(chosen ? Color.primary.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .help("Funktioner, ikon, genveje, knapper og stemmer")
    }
}

/// Øverst på indstillingssiderne: fanerne, med billede over ordet, så syv kan stå ved siden af hinanden.
private struct SettingsTabs: View {
    @ObservedObject var model: MainWindowModel
    let pages: [MainPage]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(pages) { page in
                let chosen = model.page == page
                Button { model.page = page } label: {
                    VStack(spacing: 4) {
                        IconTile(symbol: page.symbol, color: page.color, size: 26)
                        Text(page.title).font(.system(size: 12, weight: chosen ? .semibold : .regular))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(chosen ? Color.primary.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
            }
        }
        .frame(maxWidth: 620)
    }
}

/// Overskriften øverst på hver side: ikon, titel, én kort sætning og "Hør".
private struct PageHeader: View {
    let page: MainPage
    let isPlaying: Bool
    let onListen: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            IconTile(symbol: page.symbol, color: page.color, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(page.title).font(.system(size: 26, weight: .bold))
                Text(page.subtitle).font(.title3).foregroundStyle(.secondary)
            }
            Spacer()
            ListenButton(isPlaying: isPlaying, action: onListen)
        }
    }
}

/// Ét trin i "Sådan gør du": billede, nummer og ét ord.
private struct HowToStep<Picture: View>: View {
    let number: Int
    let title: String
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        VStack(spacing: 8) {
            picture().frame(height: 48)
            HStack(spacing: 6) {
                Text("\(number)").font(.caption.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 18, height: 18).background(Color.accentColor, in: Circle())
                Text(title).font(.headline)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// En valgmulighed med billede, kort titel og kontakt. Den lange forklaring står i hjælpeteksten.
struct OptionRow: View {
    let symbol: String
    let color: Color
    let title: String
    let subtitle: String
    let help: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: symbol, color: color, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.large)
        }
        .padding(.vertical, 6)
        .help(help)
    }
}

/// Én linje i listen over programmer, hvor det gule felt virker eller ikke virker.
private struct AppSupportRow: View {
    let symbol: String
    let color: Color
    let apps: String
    let help: String

    var body: some View {
        Label {
            Text(apps)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .help(help)
    }
}

/// Vejledning, når Baymows danske hovedstemme, Sara (forbedret), ikke er hentet endnu.
private struct MainVoiceGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(symbol: "arrow.down", color: .green, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hent Sara (forbedret)").font(.headline)
                    Text("Den bedste danske stemme. Gratis.").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                GuideStep(number: 1, symbol: "gearshape.fill", text: "Tryk på Åbn nedenfor.")
                GuideStep(number: 2, symbol: "list.bullet", text: "Vælg Administrer stemmer…")
                GuideStep(number: 3, symbol: "arrow.down.circle.fill", text: "Find Dansk → Sara (forbedret).")
                GuideStep(number: 4, symbol: "arrow.uturn.backward", text: "Kom tilbage hertil.")
            }
            Button { VoiceLibrary.openVoiceSettings() } label: { Label("Åbn Systemindstillinger", systemImage: "gearshape") }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .help("Vejen er: \(VoiceLibrary.voiceSettingsPath)")
        }
        .padding(.vertical, 6)
    }
}

/// Én stemme i biblioteket: navn, en rolig linje om den, og knapper med ikoner.
private struct VoiceRowView: View {
    let row: VoiceLibrary.Row
    @ObservedObject var model: MainWindowModel
    @ObservedObject var settings: SettingsStore
    @ObservedObject var downloader: ModelDownloader
    @State private var confirmRemoval = false

    /// En pakke med flere stemmer fjernes samlet, og det skal man vide først.
    private func remove(_ entry: DownloadableVoice) {
        if entry.members.count > 1 { confirmRemoval = true } else { downloader.remove(entry) }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: row.isChosen ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 20))
                .foregroundStyle(row.isChosen ? Color.accentColor : Color.secondary.opacity(0.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(row.name).font(.body.weight(row.isChosen ? .semibold : .regular))
                Label(row.details, systemImage: row.isBlockedByExam ? "lock.fill"
                      : row.kind == .system ? "desktopcomputer" : "arrow.down.circle")
                    .font(.caption).foregroundStyle(.secondary)
                    .help(row.help)
                if let credit = row.downloadable?.credit {
                    Link(destination: credit.url) {
                        Label("Lavet af \(credit.creator) · \(credit.license)", systemImage: "person").foregroundStyle(Color(nsColor: .secondaryLabelColor))
                    }
                    .font(.caption)
                        .help(row.downloadable?.licenseNote ?? "")
                }
            }
            Spacer()
            if let voice = row.installed {
                let isPlaying = model.playing == "sample:\(voice.id)"
                Button { model.playSample(voice) } label: {
                    Image(systemName: isPlaying ? "stop.circle.fill" : "play.circle.fill").font(.system(size: 24))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .help(isPlaying ? "Stop" : "Hør stemmen")
                .accessibilityLabel(isPlaying ? "Stop" : "Hør \(row.name)")
                Group {
                    if row.isChosen {
                        Text("Valgt").foregroundStyle(.secondary)
                    } else {
                        Button("Vælg") { settings.preferredVoiceIDs[voice.language.rawValue] = voice.id }
                            .help("Brug denne stemme til \(voice.language.displayName.lowercased())")
                    }
                }
                .frame(minWidth: 64)
            }
            if let entry = row.downloadable {
                Button { remove(entry) } label: { Image(systemName: "trash") }
                    .help(entry.members.count > 1 ? "Fjern \(entry.name)" : "Fjern stemmen")
                    .accessibilityLabel("Fjern \(entry.members.count > 1 ? entry.name : row.name)")
                    .alert("Fjern \(entry.name)?", isPresented: $confirmRemoval) {
                        Button("Fjern begge", role: .destructive) { downloader.remove(entry) }
                        Button("Behold", role: .cancel) {}
                    } message: {
                        Text("De hører sammen, så begge bliver fjernet. Du kan tilføje dem igen fra baymow.com.")
                    }
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(row.name), \(row.details)\(row.isChosen ? ", valgt" : "")")
    }
}
