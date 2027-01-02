import SwiftUI

/// Hvad skal Baymow kunne? (AP-84, AP-87 og AP-98). Brugeren slår selv hver del til og fra, i lige den blanding, der passer.
/// Alt kan altid ses og vælges. Brugerens ønske 27. december 2026: Skole, Studie, Arbejde og Bare læse op er kun
/// **eksempler** på normale opsætninger. Et eksempel sætter kontakterne, og så kan man rette til.
enum UsePurpose: String, CaseIterable, Identifiable {
    case school, study, work, readOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .school: return "Skole"
        case .study: return "Studie"
        case .work: return "Arbejde"
        case .readOnly: return "Bare læse op"
        }
    }

    var symbol: String {
        switch self {
        case .school: return "backpack.fill"
        case .study: return "graduationcap.fill"
        case .work: return "briefcase.fill"
        case .readOnly: return "speaker.wave.2.fill"
        }
    }

    var color: Color {
        switch self {
        case .school: return .green
        case .study: return .blue
        case .work: return .indigo
        case .readOnly: return .orange
        }
    }

    /// De dele, eksemplet slår til. Mail er ikke med i noget eksempel: den bruger internet og kræver en nøgle, så den
    /// skal brugeren selv slå til.
    var features: Set<PurposeFeature> {
        switch self {
        case .school, .study: return [.screenText, .writing, .spelling, .exam]
        case .work: return [.screenText, .writing, .spelling]
        case .readOnly: return []
        }
    }
}

/// De dele, brugeren kan slå til og fra. Oplæsningen er altid slået til og står ikke her.
enum PurposeFeature: String, CaseIterable, Identifiable {
    case screenText, writing, spelling, mailReply, sparring, exam

    var id: String { rawValue }

    /// Funktionens knap, så ikon og farve genkendes overalt. Siden Eksamen har ingen knap.
    private var button: ActionBarButton? {
        switch self {
        case .screenText: return .screenText
        case .writing: return .writing
        case .spelling: return .spelling
        case .mailReply: return .mailReply
        case .sparring: return .sparring
        case .exam: return nil
        }
    }

    var symbol: String { button?.symbol ?? MainPage.exam.symbol }
    @MainActor var color: Color { button?.color ?? MainPage.exam.color }
    var help: String {
        button?.help ?? "Viser siden Eksamen under Indstillinger. Dér slår du eksamenstilstand til før en prøve. Kontakten her slår den ikke til."
    }

    var title: String {
        switch self {
        case .screenText: return "Tekst fra skærmen"
        case .writing: return "Hør det, du skrev"
        case .spelling: return "Ret stavning"
        case .mailReply: return "Svar på mail"
        case .sparring: return "Spørg om en mail"
        case .exam: return "Vis siden Eksamen"
        }
    }

    var detail: String {
        switch self {
        case .screenText: return "Billeder og PDF'er."
        case .writing: return "Sætningen før markøren."
        case .spelling: return "Din egen tekst."
        case .mailReply: return "Apple Mail. Bruger internet og en nøgle."
        case .sparring: return "Apple Mail. Bruger internet og en nøgle."
        case .exam: return "Dér kan du spærre AI og internet til en prøve."
        }
    }

    /// Mail-hjælpen sender tekst til ChatGPT eller Claude og kræver brugerens egen nøgle.
    var usesInternet: Bool { self == .mailReply || self == .sparring }
}

/// Bindeled til funktionernes egne indstillinger. Ændringerne slår igennem straks: `AppShell` følger de samme felter
/// og registrerer genvejene.
@MainActor
final class PurposeSettings: ObservableObject {
    private enum Keys {
        static let example = "useExample"
        static let examPage = "examPageShown"
        static let chosen = "usePurposeChosen"
        /// Valgene fra AP-84 og AP-87. De bestemte også, hvad der blev vist. Læses kun, så siden Eksamen bliver, som den var.
        static let oldPurpose = "usePurpose"
        static let oldPurposes = "usePurposes"
    }

    private let defaults: UserDefaults
    let spelling: SpellingSettings
    let writing: WritingHelpSettings
    let screenText: ScreenTextSettings
    let mail: MailReplySettings

    /// Trinnet i velkomsten er klaret (brugeren har trykket "Videre").
    @Published private(set) var hasChosen: Bool
    /// Skal siden Eksamen stå under Indstillinger?
    @Published private(set) var showsExamPage: Bool
    /// Det eksempel, brugeren sidst trykkede på.
    @Published private var lastExample: UsePurpose?

    /// - Parameter alreadySetUp: brugeren har gennemført velkomsten før dette trin fandtes. Så er trinnet klaret, og
    ///   intet ændres ved deres funktioner.
    init(defaults: UserDefaults = .standard, spelling: SpellingSettings, writing: WritingHelpSettings,
         screenText: ScreenTextSettings, mail: MailReplySettings, alreadySetUp: Bool) {
        self.defaults = defaults
        self.spelling = spelling
        self.writing = writing
        self.screenText = screenText
        self.mail = mail
        hasChosen = defaults.bool(forKey: Keys.chosen) || alreadySetUp
        lastExample = defaults.string(forKey: Keys.example).flatMap(UsePurpose.init(rawValue:))
        let old = defaults.stringArray(forKey: Keys.oldPurposes) ?? [defaults.string(forKey: Keys.oldPurpose)].compactMap { $0 }
        let shownBefore = old.isEmpty ? alreadySetUp : old.contains("school") || old.contains("study")
        showsExamPage = defaults.object(forKey: Keys.examPage) as? Bool ?? shownBefore
    }

    // MARK: Hver del for sig

    func isOn(_ feature: PurposeFeature) -> Bool {
        switch feature {
        case .screenText: return screenText.isEnabled
        case .writing: return writing.isEnabled
        case .spelling: return spelling.isEnabled
        case .mailReply: return mail.isEnabled
        case .sparring: return mail.sparringEnabled
        case .exam: return showsExamPage
        }
    }

    func set(_ feature: PurposeFeature, _ on: Bool) {
        guard isOn(feature) != on else { return }
        objectWillChange.send()
        switch feature {
        case .screenText: screenText.isEnabled = on
        case .writing: writing.isEnabled = on
        case .spelling: spelling.isEnabled = on
        case .mailReply: mail.isEnabled = on
        case .sparring: mail.sparringEnabled = on
        case .exam:
            showsExamPage = on
            defaults.set(on, forKey: Keys.examPage)
        }
    }

    // MARK: Alt på én gang

    var features: Set<PurposeFeature> { Set(PurposeFeature.allCases.filter(isOn)) }

    func setAll(_ on: Bool) { PurposeFeature.allCases.forEach { set($0, on) } }

    /// Sætter kontakterne som i eksemplet.
    func use(_ example: UsePurpose) {
        PurposeFeature.allCases.forEach { set($0, example.features.contains($0)) }
        // Eksemplet til skolen er uden internet, også i stavehjælpen. Man kan selv slå det til igen på siden Stavning.
        if example == .school {
            if spelling.cloudEnabled { spelling.cloudEnabled = false }
            if spelling.level == .clarity { spelling.level = .standard }   // kræver internet
        }
        lastExample = example
        defaults.set(example.rawValue, forKey: Keys.example)
    }

    /// Eksemplet, der passer på kontakterne lige nu. Nil, når brugeren har sin helt egen blanding.
    var example: UsePurpose? { lastExample.flatMap { $0.features == features ? $0 : nil } }

    // MARK: Hvad skal vises?

    /// Er eksamenstilstand slået til, vises siden altid – ellers kunne den ikke slås fra.
    func offersExam(examIsOn: Bool) -> Bool { examIsOn || showsExamPage }

    /// Har brugeren hentet en stemme, der er lavet med AI? Sættes af `AppShell` (AP-105).
    var hasAIVoice: () -> Bool = { false }

    /// En undtagelse i eksamenstilstand vises kun for det, der er slået til.
    func offersException(for feature: ExamFeature) -> Bool {
        switch feature {
        case .localAI: return spelling.isEnabled
        case .spellingCloud: return spelling.isEnabled && spelling.cloudEnabled
        case .mailReply: return mail.isEnabled
        case .sparring: return mail.sparringEnabled
        case .aiVoice: return hasAIVoice()
        case .voiceDownload: return true
        }
    }

    /// Brugeren trykker "Videre": trinnet er klaret. Intet ekstra slået til er også et valg.
    func confirm() {
        hasChosen = true
        defaults.set(true, forKey: Keys.chosen)
        defaults.set(showsExamPage, forKey: Keys.examPage)
    }

    /// Det, "Hør"-knappen læser op i trinnet.
    static let explanation = "Hvad skal Baymow kunne? Slå hver del til eller fra, lige som du vil. Er du i tvivl, så tryk på et eksempel: skole, studie, arbejde eller bare læse op. Så slår Baymow det til, som mange bruger, og du kan rette til bagefter. Tryk så på videre. Du kan altid ændre det under Indstillinger."
}

/// Kontakterne til hver del, med eksempler øverst. Bruges både i velkomsten og under Indstillinger.
struct PurposeStepView: View {
    @ObservedObject var purposes: PurposeSettings
    // Følger funktionernes egne felter, så kontakterne altid viser sandheden.
    @ObservedObject var spelling: SpellingSettings
    @ObservedObject var writing: WritingHelpSettings
    @ObservedObject var screenText: ScreenTextSettings
    @ObservedObject var mail: MailReplySettings
    /// Under Indstillinger er der ingen "Videre".
    let onFeaturesPage: Bool

    init(purposes: PurposeSettings, onFeaturesPage: Bool = false) {
        self.purposes = purposes
        self.onFeaturesPage = onFeaturesPage
        spelling = purposes.spelling
        writing = purposes.writing
        screenText = purposes.screenText
        mail = purposes.mail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Start med et eksempel, eller vælg helt selv.").foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(UsePurpose.allCases) { option in
                    Button { purposes.use(option) } label: { card(option) }.buttonStyle(.plain)
                }
            }
            HStack(spacing: 8) {
                Label("Vælg selv", systemImage: "checklist").font(.headline)
                Spacer()
                Button("Slå alt til") { purposes.setAll(true) }.disabled(purposes.features.count == PurposeFeature.allCases.count)
                Button("Slå alt fra") { purposes.setAll(false) }.disabled(purposes.features.isEmpty)
            }
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: onFeaturesPage ? 10 : 5) {
                if onFeaturesPage { readingRow }   // velkomstvinduet skal kunne være på en lille skærm
                ForEach(PurposeFeature.allCases) { feature in row(feature) }
            }
            if !onFeaturesPage {
                Button { purposes.confirm() } label: { Label("Videre", systemImage: "arrow.right") }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 4)
            }
        }
    }

    private func card(_ option: UsePurpose) -> some View {
        let selected = purposes.example == option
        return VStack(spacing: 5) {
            IconTile(symbol: option.symbol, color: option.color, size: 30)
            Text(option.title).font(.callout.weight(.medium)).lineLimit(1).minimumScaleFactor(0.85)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(selected ? 0.08 : 0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .help("Et eksempel. Sætter kontakterne nedenunder. Du kan rette til bagefter.")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Oplæsningen kan ikke slås fra – den er Baymow.
    private var readingRow: some View {
        HStack(spacing: 10) {
            IconTile(symbol: ActionBarButton.read.symbol, color: ActionBarButton.read.color, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text("Læs op")
                Text("Altid slået til.").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.green)
                .accessibilityLabel("Altid slået til")
        }
        .help(ActionBarButton.read.help)
    }

    private func row(_ feature: PurposeFeature) -> some View {
        Toggle(isOn: Binding(get: { purposes.isOn(feature) }, set: { purposes.set(feature, $0) })) {
            HStack(spacing: 10) {
                IconTile(symbol: feature.symbol, color: feature.color, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(feature.title)
                    Text(feature.detail).font(.callout).foregroundStyle(.secondary)
                }
                if feature.usesInternet {
                    Image(systemName: "globe").foregroundStyle(.secondary)
                        .help("Bruger internet. Du skal have en nøgle til ChatGPT eller Claude.")
                        .accessibilityLabel("Bruger internet")
                }
                Spacer()
            }
        }
        .toggleStyle(.switch)
        .help(feature.help)
    }
}

/// Fanen Funktioner under Indstillinger.
struct FeaturesPage: View {
    let purposes: PurposeSettings

    var body: some View {
        Section {
            PurposeStepView(purposes: purposes, onFeaturesPage: true).padding(.vertical, 6)
        }
    }
}
