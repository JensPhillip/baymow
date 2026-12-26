import SwiftUI

/// "Hvad skal du bruge Baymow til?" (AP-84 og AP-87, brugerens ønsker 17. og 26. december 2026): brugeren vælger ud fra
/// sin hverdag, ikke ud fra funktioner. Baymow slår de dele til, der passer – og viser slet ikke resten.
///
/// Man kan vælge flere: en studerende med arbejde får begge dele. En elev møder aldrig mail, nøgler eller internet,
/// og en på arbejde møder ikke eksamen. Vælger brugeren ingenting, ændres og skjules intet.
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

    var detail: String {
        switch self {
        case .school: return "Folkeskole og gymnasium."
        case .study: return "Efter gymnasiet."
        case .work: return "Tekster og mails."
        case .readOnly: return "Kun oplæsning."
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

    /// De funktioner, valget slår til. Mail er ikke med: den kræver en nøgle, og ikke alle på arbejde skriver mails.
    var features: Set<PurposeFeature> {
        switch self {
        case .school, .study: return [.screenText, .writing, .spelling]
        case .work: return [.screenText, .writing, .spelling]
        case .readOnly: return []
        }
    }

    /// De funktioner, brugeren kan se og selv slå til. Resten nævnes ikke.
    var offered: Set<PurposeFeature> {
        switch self {
        case .school, .study: return features
        case .work: return features.union([.mailReply, .sparring])
        case .readOnly: return [.screenText, .writing]
        }
    }

    /// Eksamenstilstand er kun for dem, der går til prøver.
    var offersExam: Bool { self == .school || self == .study }

    /// Hjælp via internet kræver en konto hos ChatGPT eller Claude og er for voksne. I folkeskolens prøver er
    /// tekstskabende AI forbudt, så en elev skal heller ikke kunne tillade den i eksamenstilstand.
    var isForAdults: Bool { self == .study || self == .work }

    /// "Bare læse op" kan ikke vælges sammen med andet.
    var isExclusive: Bool { self == .readOnly }
}

/// De funktioner, trinnet kan slå til og fra. Oplæsningen er altid slået til og står ikke her.
enum PurposeFeature: String, CaseIterable, Identifiable {
    case screenText, writing, spelling, mailReply, sparring

    var id: String { rawValue }

    /// Samme ikon og farve som funktionens knap, så den genkendes overalt.
    var button: ActionBarButton {
        switch self {
        case .screenText: return .screenText
        case .writing: return .writing
        case .spelling: return .spelling
        case .mailReply: return .mailReply
        case .sparring: return .sparring
        }
    }

    var title: String {
        switch self {
        case .screenText: return "Tekst fra skærmen"
        case .writing: return "Hør det, du skrev"
        case .spelling: return "Ret stavning"
        case .mailReply: return "Svar på mail"
        case .sparring: return "Spørg om en mail"
        }
    }

    var detail: String {
        switch self {
        case .screenText: return "Billeder og PDF'er."
        case .writing: return "Sætningen før markøren."
        case .spelling: return "Din egen tekst."
        case .mailReply: return "Apple Mail. Bruger internet og en nøgle."
        case .sparring: return "Apple Mail. Bruger internet og en nøgle."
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
        static let purposes = "usePurposes"
        /// Det ene valg fra AP-84. "study" hed dengang "Studie og skole" og bliver til Skole, så en elev ikke pludselig
        /// får tilbudt hjælp via internet. En studerende kan selv vælge Studie til.
        static let singlePurpose = "usePurpose"
        static let chosen = "usePurposeChosen"
    }

    private let defaults: UserDefaults
    let spelling: SpellingSettings
    let writing: WritingHelpSettings
    let screenText: ScreenTextSettings
    let mail: MailReplySettings

    /// Det, brugeren har valgt. Tom, indtil der er valgt – så vises alt.
    @Published private(set) var purposes: Set<UsePurpose>
    /// Trinnet er klaret (brugeren har trykket "Videre").
    @Published private(set) var hasChosen: Bool

    /// - Parameter alreadySetUp: brugeren har gennemført velkomsten før dette trin fandtes. Så er trinnet klaret, og
    ///   intet ændres ved deres funktioner.
    init(defaults: UserDefaults = .standard, spelling: SpellingSettings, writing: WritingHelpSettings,
         screenText: ScreenTextSettings, mail: MailReplySettings, alreadySetUp: Bool) {
        self.defaults = defaults
        self.spelling = spelling
        self.writing = writing
        self.screenText = screenText
        self.mail = mail
        let old = defaults.string(forKey: Keys.singlePurpose).map { $0 == "study" ? UsePurpose.school.rawValue : $0 }
        let saved = defaults.stringArray(forKey: Keys.purposes) ?? [old].compactMap { $0 }
        purposes = Set(saved.compactMap(UsePurpose.init(rawValue:)))
        hasChosen = defaults.bool(forKey: Keys.chosen) || alreadySetUp
    }

    /// Tilføjer valget – eller fjerner det, hvis det allerede er valgt. Det sidste valg kan ikke fjernes, kun skiftes.
    ///
    /// Det, brugeren selv har slået til eller fra, bliver stående, så længe et af valgene stadig byder på det.
    func toggle(_ purpose: UsePurpose) {
        let before = purposes
        var after = before
        if before.contains(purpose) {
            after.remove(purpose)
            if after.isEmpty { return }
        } else if purpose.isExclusive {
            after = [purpose]
        } else {
            after = before.filter { !$0.isExclusive }.union([purpose])
        }
        purposes = after
        defaults.set(after.map(\.rawValue).sorted(), forKey: Keys.purposes)

        // "Bare læse op" betyder bare læse op: alt andet slås fra. Ellers røres kun det, valget ændrer.
        let startsOver = purpose.isExclusive
        let alreadyThere = before.filter { after.contains($0) }.reduce(into: Set<PurposeFeature>()) { $0.formUnion($1.features) }
        for feature in PurposeFeature.allCases {
            let wanted = after.contains { $0.features.contains(feature) }
            if startsOver { set(feature, wanted) }
            else if !after.contains(where: { $0.offered.contains(feature) }) { set(feature, false) }
            else if after.contains(purpose), wanted, !alreadyThere.contains(feature) { set(feature, true) }
        }
        // En elev skal ikke kunne sende tekst ud på internettet med en kontakt, der ikke længere kan ses.
        if !after.contains(where: \.isForAdults) {
            if spelling.cloudEnabled { spelling.cloudEnabled = false }
            if spelling.level == .clarity { spelling.level = .standard }   // kræver internet
        }
    }

    // MARK: Hvad skal vises?

    /// Skal funktionen nævnes for brugeren? Er den slået til, kan den altid ses, så den også kan slås fra.
    func offers(_ feature: PurposeFeature) -> Bool {
        purposes.isEmpty || isOn(feature) || purposes.contains { $0.offered.contains(feature) }
    }

    /// Er eksamenstilstand slået til, vises den altid – ellers kunne den ikke slås fra.
    func offersExam(examIsOn: Bool) -> Bool {
        examIsOn || purposes.isEmpty || purposes.contains(where: \.offersExam)
    }

    /// Skal brugeren kunne tillade dette i eksamenstilstand? En elev får ingen undtagelser for AI.
    func offersException(for feature: ExamFeature) -> Bool {
        switch feature {
        case .localAI: return purposes.isEmpty || purposes.contains(where: \.isForAdults)
        case .spellingCloud: return offersInternetSpelling
        case .mailReply: return offers(.mailReply)
        case .sparring: return offers(.sparring)
        case .voiceDownload: return true
        }
    }

    var offersInternetSpelling: Bool {
        purposes.isEmpty || spelling.cloudEnabled || purposes.contains(where: \.isForAdults)
    }

    /// Brugeren trykker "Videre": trinnet er klaret.
    func confirm() {
        guard !purposes.isEmpty else { return }
        hasChosen = true
        defaults.set(true, forKey: Keys.chosen)
    }

    func isOn(_ feature: PurposeFeature) -> Bool {
        switch feature {
        case .screenText: return screenText.isEnabled
        case .writing: return writing.isEnabled
        case .spelling: return spelling.isEnabled
        case .mailReply: return mail.isEnabled
        case .sparring: return mail.sparringEnabled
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
        }
    }

    /// Det, "Hør"-knappen læser op i trinnet.
    static let explanation = "Hvad skal du bruge Baymow til? Skole, studie, arbejde eller bare læse op? Du må gerne vælge flere. Så får du kun de dele, der passer til dig. Du kan selv slå hver del til eller fra. Tryk så på videre. Du kan altid ændre det senere i Baymow."
}

/// De tre store valg i velkomsten og listen over funktioner med kontakter.
struct PurposeStepView: View {
    @ObservedObject var purposes: PurposeSettings
    // Følger funktionernes egne felter, så kontakterne altid viser sandheden.
    @ObservedObject var spelling: SpellingSettings
    @ObservedObject var writing: WritingHelpSettings
    @ObservedObject var screenText: ScreenTextSettings
    @ObservedObject var mail: MailReplySettings
    /// På siden Funktioner (AP-85): listen står altid fremme, oplæsningen står øverst, og der er ingen "Videre".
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ForEach(UsePurpose.allCases) { option in
                    Button { purposes.toggle(option) } label: { card(option) }.buttonStyle(.plain)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Label("Du må gerne vælge flere.", systemImage: "checkmark.circle").font(.callout).foregroundStyle(.secondary)

            if onFeaturesPage || !purposes.purposes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label(onFeaturesPage ? "Det bruger du" : "Det får du", systemImage: "checklist").font(.headline)
                    if onFeaturesPage { readingRow }
                    ForEach(PurposeFeature.allCases.filter(purposes.offers)) { feature in row(feature) }
                    if purposes.purposes.contains(where: \.offersExam) { examRow }
                }
            }
            if !onFeaturesPage && !purposes.purposes.isEmpty {
                Button { purposes.confirm() } label: { Label("Videre", systemImage: "arrow.right") }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }

    private func card(_ option: UsePurpose) -> some View {
        let selected = purposes.purposes.contains(option)
        return VStack(spacing: 8) {
            IconTile(symbol: option.symbol, color: option.color, size: 44)
            Text(option.title).font(.headline).multilineTextAlignment(.center)
            Text(option.detail).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title2).foregroundStyle(selected ? Color.accentColor : .secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.primary.opacity(selected ? 0.08 : 0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 14))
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

    /// Eksamenstilstand er ikke en funktion, der slås til her – kun en besked om, at den findes.
    private var examRow: some View {
        HStack(spacing: 10) {
            IconTile(symbol: MainPage.exam.symbol, color: MainPage.exam.color, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text("Eksamenstilstand")
                Text("Til prøver. Den ligger under Indstillinger.").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ feature: PurposeFeature) -> some View {
        Toggle(isOn: Binding(get: { purposes.isOn(feature) }, set: { purposes.set(feature, $0) })) {
            HStack(spacing: 10) {
                IconTile(symbol: feature.button.symbol, color: feature.button.color, size: 26)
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
        .help(feature.button.help)
    }
}

/// Siden Funktioner i hovedvinduet (AP-85): vælg hurtigt efter formål, eller slå hver del til og fra.
struct FeaturesPage: View {
    let purposes: PurposeSettings

    var body: some View {
        Section {
            PurposeStepView(purposes: purposes, onFeaturesPage: true)
                .padding(.vertical, 6)
        } footer: {
            Label("Du ser kun det, der passer til dit valg. Vælg mere for at få flere dele.", systemImage: "square.grid.2x2")
                .font(.callout).foregroundStyle(.secondary)
        }
    }
}
