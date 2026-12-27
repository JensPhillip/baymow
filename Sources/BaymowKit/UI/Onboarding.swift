import AppKit
import SwiftUI
import Combine
import BaymowCore

/// Førstegangsopsætningen (AP-41): seks trin fra første start til første oplæsning, uden tekniske ord.
/// Trinnet "purpose" (AP-84) spørger: hvad skal Baymow kunne? Trinnet "controls" (AP-77) spørger: med eller
/// uden knapper på skærmen? Trinnet "icon" (AP-98): hvordan skal Baymow se ud?
enum OnboardingStep: Int, CaseIterable, Comparable {
    case permission, voice, purpose, controls, icon, tryIt, done

    static func < (a: OnboardingStep, b: OnboardingStep) -> Bool { a.rawValue < b.rawValue }

    /// Det trin, brugeren er nået til. Trin, der allerede er klaret (fx adgang givet tidligere), springes over.
    static func current(hasPermission: Bool, hasMainVoice: Bool, skippedVoice: Bool, hasChosenPurpose: Bool = true,
                        hasChosenControls: Bool = true, hasChosenIcon: Bool = true, hasRead: Bool) -> OnboardingStep {
        if !hasPermission { return .permission }
        if !hasMainVoice && !skippedVoice { return .voice }
        if !hasChosenPurpose { return .purpose }
        if !hasChosenControls { return .controls }
        if !hasChosenIcon { return .icon }
        if !hasRead { return .tryIt }
        return .done
    }
}

/// Tilstanden bag velkomstvinduet. Følger med i adgang og stemmer af sig selv, og får besked fra `AppShell`,
/// når en oplæsning er startet.
@MainActor
final class OnboardingModel: ObservableObject {
    @Published private(set) var hasPermission = TextCaptureService.hasPermission
    @Published private(set) var hasMainVoice = false
    @Published var skippedVoice = false
    @Published private(set) var hasRead = false

    var step: OnboardingStep {
        OnboardingStep.current(hasPermission: hasPermission, hasMainVoice: hasMainVoice, skippedVoice: skippedVoice,
                               hasChosenPurpose: purposes?.hasChosen ?? true,
                               hasChosenControls: controls?.hasChosen ?? true,
                               hasChosenIcon: icon?.hasChosen ?? true, hasRead: hasRead)
    }

    /// Et klaret trin, brugeren har åbnet igen med "Skift".
    @Published var reopened: OnboardingStep?
    /// Trinnet, der er åbent på skærmen.
    var shownStep: OnboardingStep { reopened ?? step }

    /// Hvad skal Baymow kunne? (AP-84). Nil i værktøjer uden funktionerne.
    let purposes: PurposeSettings?

    /// Brugeren vælger selv ikon (AP-98). Nil i værktøjer uden valget.
    let icon: AppIconSettings?

    /// Knapper eller ej (AP-77). Nil i værktøjer uden knapbjælke.
    let controls: ActionBarSettings?

    /// Det, brugeren har valgt i trinnet "Knapper på skærmen".
    var controlChoice: ControlPreference? {
        guard let controls, controls.hasChosen else { return nil }
        return controls.isEnabled ? .withButtons : .withoutButtons
    }

    func choose(_ choice: ControlPreference) {
        objectWillChange.send()
        controls?.choose(buttons: choice == .withButtons)
        reopened = nil
    }

    func choose(_ choice: AppIconChoice) {
        icon?.choose(choice)
        reopened = nil
    }

    /// Antal trin, skrevet med ord.
    var stepCount: String { ["Fire", "Fem", "Seks"][(purposes == nil ? 0 : 1) + (icon == nil ? 0 : 1)] }

    let settings: SettingsStore
    private let catalog: VoiceCatalog
    private let sampleEngine: SpeechEngine
    private var timer: Timer?
    private var cancellables: Set<AnyCancellable> = []

    /// Eksempelteksten i trin 3. Kort, almindelig dansk – ingen tal eller forkortelser.
    static let sampleText = "Velkommen til Baymow. Når du markerer en tekst og trykker på genvejen, bliver teksten læst højt for dig. Det virker i næsten alle programmer på din Mac."

    init(settings: SettingsStore, catalog: VoiceCatalog, sampleEngine: SpeechEngine, controls: ActionBarSettings? = nil,
         purposes: PurposeSettings? = nil, icon: AppIconSettings? = nil) {
        self.settings = settings
        self.controls = controls
        self.purposes = purposes
        self.icon = icon
        self.catalog = catalog
        self.sampleEngine = sampleEngine
        hasMainVoice = !VoiceLibrary.needsMainVoiceGuide(installed: catalog.voices)
        catalog.$voices.sink { [weak self] voices in
            guard self?.isPreview == false else { return }
            self?.hasMainVoice = !VoiceLibrary.needsMainVoiceGuide(installed: voices)
        }.store(in: &cancellables)
        // Klares trinnet, skal vinduet gå videre til næste trin.
        purposes?.$hasChosen.dropFirst().sink { [weak self] _ in
            self?.objectWillChange.send()
            self?.reopened = nil
        }.store(in: &cancellables)
        icon?.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
    }

    /// Kaldes, når vinduet vises: adgangen tjekkes jævnligt, så trin 1 klares af sig selv.
    func startWatching() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func stopWatching() {
        timer?.invalidate()
        timer = nil
        playToken += 1
        sampleEngine.stop()
        playing = nil
    }

    /// Til skærmbilleder: trin 1 og 2 står som klaret, og intet tjekkes.
    private var isPreview = false
    func showPurposeStepForPreview() {
        isPreview = true
        hasPermission = true
        hasMainVoice = true
    }

    func showControlsStepForPreview() {
        isPreview = true
        hasPermission = true
        hasMainVoice = true
    }

    private func refresh() {
        guard !isPreview else { return }
        let trusted = TextCaptureService.hasPermission
        if trusted != hasPermission { hasPermission = trusted }
        catalog.refresh()
    }

    /// `AppShell` melder, at en oplæsning er startet – så har brugeren prøvet genvejen.
    func readingStarted() { hasRead = true }

    func requestPermission() {
        TextCaptureService.requestPermission()
        TextCaptureService.openAccessibilitySettings()
    }

    /// Det, der bliver læst op lige nu, så knappen kan vise "Stop".
    @Published private(set) var playing: String?
    private var playToken = 0

    /// Læser op, eller stopper, hvis det samme allerede bliver læst op.
    private func toggle(_ id: String, text: String) {
        let wasPlaying = playing == id
        playToken += 1
        sampleEngine.stop()
        playing = nil
        // Prøven bruger Apples motor; er en anden motors stemme valgt, høres Apples bedste danske stemme.
        let voices = catalog.voices(for: .danish).filter { $0.engineID == sampleEngine.engineID }
        guard !wasPlaying,
              let voice = voices.first(where: { $0.id == VoiceLibrary.mainDanishVoiceID }) ?? voices.first else { return }
        let token = playToken
        playing = id
        sampleEngine.speak(sampleEngine.spokenText(text), voice: voice, rate: settings.rate) { [weak self] event in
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

    func playVoiceSample() { toggle("sample", text: Language.danish.sampleText) }

    /// Det, "Hør"-knappen læser op for det trin, brugeren er nået til.
    func explanation(shortcut: Shortcut) -> String {
        switch shownStep {
        case .permission:
            return "Første trin. Baymow skal have lov til at se den tekst, du markerer. Tryk på knappen Giv lov. Find Baymow på listen, og slå kontakten til."
        case .voice:
            return "Andet trin. Hent den gode danske stemme, Sara forbedret. Den er gratis. Tryk på knappen, og følg de fire trin på skærmen."
        case .purpose:
            return "Tredje trin. " + PurposeSettings.explanation
        case .controls:
            return (purposes == nil ? "Tredje trin." : "Fjerde trin.") + " Vil du have knapper på skærmen? Med knapper står der et lille Baymow logo på skærmen. Hold musen over det, og tryk på en knap. Tasterne på tastaturet virker også. Uden knapper bruger du kun tasterne. Du kan altid skifte under Indstillinger."
        case .icon:
            return (purposes == nil ? "Fjerde trin." : "Femte trin.") + " Vælg Baymows ikon. Det er det lille billede, du ser øverst på skærmen og i rækken med programmer. Gåsen er Baymows logo og er standard. Den store gås er hele gåsen med hoved og hals. Det diskrete ikon falder i ét med dine andre programmer. Du kan altid skifte under Indstillinger."
        case .tryIt:
            let button = controls?.isEnabled == true ? " Eller hold musen over Baymow logoet, og tryk på Læs op." : ""
            return "Sidste trin. Markér teksten i feltet med musen. Tryk så på \(shortcut.spokenKeys) på samme tid.\(button)"
        case .done:
            return "Det virkede. Nu kan du gøre det samme i alle andre programmer."
        }
    }

    func speakExplanation() { toggle("help", text: explanation(shortcut: settings.shortcut)) }

    func finish() {
        settings.hasCompletedOnboarding = true
    }
}

// MARK: - Visning

struct OnboardingView: View {
    @ObservedObject var model: OnboardingModel
    @ObservedObject var settings: SettingsStore
    /// Pladsen på skærmen. Er trinnet højere, kan man rulle. Nil: tegn det hele (skærmbilleder).
    var maxHeight: CGFloat?
    let onClose: () -> Void

    @State private var height: CGFloat = 640

    var body: some View {
        Group {
            if let maxHeight {
                ScrollView {
                    content.background(GeometryReader { space in
                        Color.clear.onAppear { height = space.size.height }
                            .onChange(of: space.size.height) { _, new in height = new }
                    })
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(height, maxHeight))
            } else {
                content
            }
        }
        .frame(width: 600)
        .onAppear { model.startWatching() }
        .onDisappear { model.stopWatching() }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .center, spacing: 14) {
                BaymowMark(size: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Velkommen til Baymow").font(.largeTitle.weight(.semibold))
                    Text("\(model.stepCount) små trin, så læser Baymow for dig.")
                        .font(.title3).foregroundStyle(.secondary)
                }
                Spacer()
                ListenButton(isPlaying: model.playing == "help") { model.speakExplanation() }
            }

            StepCard(number: 1, symbol: "lock.open.fill", title: "Giv Baymow lov",
                     state: state(for: .permission)) {
                Label("Teksten bliver på din Mac.", systemImage: "lock.shield.fill").foregroundStyle(.secondary)
                GuideStep(number: 1, symbol: "hand.tap.fill", text: "Tryk på Giv lov.")
                GuideStep(number: 2, symbol: "switch.2", text: "Find Baymow, og slå kontakten til.")
                Button { model.requestPermission() } label: { Label("Giv lov", systemImage: "lock.open.fill") }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .help("Måske skal du skrive din adgangskode.")
            }

            StepCard(number: 2, symbol: "person.wave.2.fill", title: "Hent den danske stemme",
                     state: state(for: .voice)) {
                if model.hasMainVoice {
                    Label("Sara (forbedret) er klar.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    Button { model.playVoiceSample() } label: {
                        Label(model.playing == "sample" ? "Stop" : "Hør stemmen",
                              systemImage: model.playing == "sample" ? "stop.circle.fill" : "play.circle.fill")
                    }
                } else {
                    Text("Sara (forbedret) er gratis.").foregroundStyle(.secondary)
                    GuideStep(number: 1, symbol: "gearshape.fill", text: "Tryk på Åbn Systemindstillinger.")
                    GuideStep(number: 2, symbol: "list.bullet", text: "Vælg Administrer stemmer…")
                    GuideStep(number: 3, symbol: "arrow.down.circle.fill", text: "Find Dansk → Sara (forbedret).")
                    GuideStep(number: 4, symbol: "arrow.uturn.backward", text: "Kom tilbage hertil.")
                    HStack {
                        Button { VoiceLibrary.openVoiceSettings() } label: {
                            Label("Åbn Systemindstillinger", systemImage: "gearshape")
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        Button("Spring over") { model.skippedVoice = true }
                            .controlSize(.large)
                            .help("Baymow bruger så en enklere stemme. Du kan hente den gode stemme senere.")
                    }
                }
            }
            if let purposes = model.purposes {
                StepCard(number: 3, symbol: "square.grid.2x2.fill", title: "Hvad skal Baymow kunne?",
                         state: state(for: .purpose), onEdit: { model.reopened = .purpose }) {
                    PurposeStepView(purposes: purposes)
                }
            }
            StepCard(number: stepNumber(3), symbol: "hand.tap.fill", title: "Knapper på skærmen?",
                     state: state(for: .controls), onEdit: { model.reopened = .controls }) {
                ControlPreferenceCards(choice: model.controlChoice) { model.choose($0) }
                Label("Du kan altid skifte under Indstillinger → Knapper.", systemImage: "gearshape")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let icon = model.icon {
                StepCard(number: stepNumber(4), symbol: "paintpalette.fill", title: "Vælg dit ikon",
                         state: state(for: .icon), onEdit: { model.reopened = .icon }) {
                    AppIconCards(icon: icon) { model.choose($0) }
                    Label("Du kan altid skifte under Indstillinger → Ikon.", systemImage: "gearshape")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            StepCard(number: stepNumber(model.icon == nil ? 4 : 5), symbol: "hand.point.up.left.fill", title: "Prøv det",
                     state: state(for: .tryIt)) {
                HStack(spacing: 12) {
                    Label("Markér teksten", systemImage: "character.cursor.ibeam")
                    Image(systemName: "arrow.right").foregroundStyle(.tertiary)
                    Text("Tryk")
                    KeyCaps(shortcut: settings.shortcut, size: 26)
                    if model.controlChoice == .withButtons {
                        Text("eller")
                        IconTile(symbol: ActionBarButton.read.symbol, color: ActionBarButton.read.color, size: 26)
                        Text("Læs op")
                    }
                }
                .font(.headline)
                SelectableText(text: OnboardingModel.sampleText)
                    .frame(height: 70)
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.secondary.opacity(0.4)))
                if model.hasRead {
                    Label("Det virkede! Gør det samme i alle programmer.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }

            HStack {
                Label("Baymow ligger i menulinjen øverst til højre.", systemImage: "menubar.arrow.up.rectangle")
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button(model.step == .done ? "Færdig" : "Luk") {
                    if model.step == .done { model.finish() }
                    onClose()
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(width: 600)
    }

    /// Trinnene efter "Hvad skal Baymow kunne?" rykker ét nummer, når det trin er med.
    private func stepNumber(_ number: Int) -> Int { model.purposes == nil ? number : number + 1 }

    private func state(for step: OnboardingStep) -> StepCard<EmptyView>.State {
        if let reopened = model.reopened {
            return step == reopened ? .active : model.step > step ? .done : .waiting
        }
        if step == .voice && model.skippedVoice && !model.hasMainVoice { return .skipped }
        if model.step > step { return .done }
        return model.step == step ? .active : .waiting
    }
}

private struct StepCard<Content: View>: View {
    enum State { case waiting, active, done, skipped }

    let number: Int
    let symbol: String
    let title: String
    let state: StepCard<EmptyView>.State
    /// Åbner et klaret trin igen.
    let onEdit: (() -> Void)?
    @ViewBuilder let content: () -> Content

    init(number: Int, symbol: String, title: String, state: StepCard<EmptyView>.State, onEdit: (() -> Void)? = nil,
         @ViewBuilder content: @escaping () -> Content) {
        self.number = number
        self.symbol = symbol
        self.title = title
        self.state = state
        self.onEdit = onEdit
        self.content = content
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(badgeColor).frame(width: 30, height: 30)
                if state == .done {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(title, systemImage: symbol).font(.title3.weight(.semibold))
                    if state == .done { Text("Klaret").font(.callout).foregroundStyle(.green) }
                    if state == .done, let onEdit {
                        Button("Skift", action: onEdit).controlSize(.small).accessibilityLabel("Skift: \(title)")
                    }
                    if state == .skipped { Text("Sprunget over").font(.callout).foregroundStyle(.secondary) }
                }
                if state == .active {
                    VStack(alignment: .leading, spacing: 8, content: content)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .opacity(state == .waiting ? 0.5 : 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Trin \(number): \(title)\(state == .done ? ", klaret" : "")")
    }

    private var badgeColor: Color {
        switch state {
        case .done: return .green
        case .active: return .accentColor
        case .waiting, .skipped: return .secondary
        }
    }
}

/// Tekst, der kan markeres, men ikke ændres. Bygger på et rigtigt tekstfelt, så både Tilgængelighed og ⌘C
/// kan hente markeringen – præcis som i andre programmer.
private struct SelectableText: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let view = scroll.documentView as! NSTextView
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.font = .systemFont(ofSize: 15)
        view.textContainerInset = NSSize(width: 6, height: 6)
        view.string = text
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        return scroll
    }

    func updateNSView(_ view: NSScrollView, context: Context) {}
}

/// Velkomstvinduet. Vises ved første start og fra menuen "Kom i gang…".
@MainActor
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private(set) var window: NSWindow?
    let model: OnboardingModel

    init(model: OnboardingModel) { self.model = model }

    func show() {
        prepareWindow(space: NSScreen.main?.visibleFrame.height ?? 800)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    /// - Parameter space: højden på skærmen uden menulinje og Dock.
    func prepareWindow(space: CGFloat) {
        if window == nil {
            let view = OnboardingView(model: model, settings: model.settings, maxHeight: space - 40) { [weak self] in self?.window?.close() }
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 640),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Kom i gang med Baymow"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: view)
            window.center()
            window.delegate = self
            self.window = window
        }
    }

    /// Trinnene er ikke lige høje. Vokser vinduet ned under skærmens kant, flyttes det op, så "Videre" altid kan nås.
    func windowDidResize(_ notification: Notification) {
        guard let window, let space = window.screen?.visibleFrame else { return }
        let y = Self.bottom(of: window.frame, in: space)
        if y != window.frame.minY { window.setFrameOrigin(NSPoint(x: window.frame.minX, y: y)) }
    }

    static func bottom(of frame: NSRect, in space: NSRect) -> CGFloat {
        min(max(frame.minY, space.minY), max(space.minY, space.maxY - frame.height))
    }
}

/// Markeret tekst i Baymows eget vindue (fx eksempelteksten i "Prøv det"). Programmers almindelige vej –
/// Tilgængelighed og ⌘C – virker ikke, når Baymow selv er forrest, så teksten læses direkte fra tekstfeltet.
@MainActor
enum OwnWindowSelection {
    static func text() -> String? {
        guard NSApp.isActive, let view = NSApp.keyWindow?.firstResponder as? NSTextView else { return nil }
        let range = view.selectedRange()
        guard range.location != NSNotFound, range.length > 0 else { return nil }
        let selected = (view.string as NSString).substring(with: range)
        return selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : selected
    }
}
