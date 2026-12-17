import SwiftUI

/// "Hvad skal du bruge Baymow til?" (AP-84, brugerens ønske 17. december 2026): et trin i velkomsten, der slår de
/// funktioner til, der passer til brugeren. Ikke alle vil have alt – en studerende har fx ikke brug for mail.
///
/// Valget forvælger kun. Bagefter vises funktionerne med en kontakt hver, så brugeren selv kan rette til.
/// Vælger brugeren ingenting, ændres intet.
enum UsePurpose: String, CaseIterable, Identifiable {
    case study, work, readOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .study: return "Studie og skole"
        case .work: return "Arbejde"
        case .readOnly: return "Bare læse op"
        }
    }

    var detail: String {
        switch self {
        case .study: return "Læs, skriv og stav."
        case .work: return "Også hjælp til mails."
        case .readOnly: return "Kun oplæsning."
        }
    }

    var symbol: String {
        switch self {
        case .study: return "graduationcap.fill"
        case .work: return "briefcase.fill"
        case .readOnly: return "speaker.wave.2.fill"
        }
    }

    var color: Color {
        switch self {
        case .study: return .blue
        case .work: return .indigo
        case .readOnly: return .orange
        }
    }

    /// De funktioner, valget slår til. Alle andre slås fra.
    var features: Set<PurposeFeature> {
        switch self {
        case .study: return [.screenText, .writing, .spelling]
        case .work: return [.writing, .spelling, .mailReply, .sparring]
        case .readOnly: return []
        }
    }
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
        static let purpose = "usePurpose"
        static let chosen = "usePurposeChosen"
    }

    private let defaults: UserDefaults
    let spelling: SpellingSettings
    let writing: WritingHelpSettings
    let screenText: ScreenTextSettings
    let mail: MailReplySettings

    /// Det, brugeren har trykket på. Nil, indtil der er valgt.
    @Published private(set) var purpose: UsePurpose?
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
        purpose = defaults.string(forKey: Keys.purpose).flatMap(UsePurpose.init(rawValue:))
        hasChosen = defaults.bool(forKey: Keys.chosen) || alreadySetUp
    }

    /// Vælger et formål og slår dets funktioner til – og de andre fra.
    func choose(_ purpose: UsePurpose) {
        self.purpose = purpose
        defaults.set(purpose.rawValue, forKey: Keys.purpose)
        for feature in PurposeFeature.allCases {
            set(feature, purpose.features.contains(feature))
        }
    }

    /// Brugeren trykker "Videre": trinnet er klaret.
    func confirm() {
        guard purpose != nil else { return }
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
    static let explanation = "Hvad skal du bruge Baymow til? Vælg studie og skole, arbejde eller bare læse op. Så slår Baymow de dele til, der passer til dig. Bagefter kan du selv slå hver del til eller fra. Tryk så på videre. Du kan altid ændre det senere i Baymow."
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
                    Button { purposes.choose(option) } label: { card(option) }.buttonStyle(.plain)
                }
            }
            .fixedSize(horizontal: false, vertical: true)

            if onFeaturesPage || purposes.purpose != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Label(onFeaturesPage ? "Det bruger du" : "Det får du", systemImage: "checklist").font(.headline)
                    if onFeaturesPage { readingRow }
                    ForEach(PurposeFeature.allCases) { feature in row(feature) }
                }
            }
            if !onFeaturesPage && purposes.purpose != nil {
                Button { purposes.confirm() } label: { Label("Videre", systemImage: "arrow.right") }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
    }

    private func card(_ option: UsePurpose) -> some View {
        let selected = purposes.purpose == option
        return VStack(spacing: 8) {
            IconTile(symbol: option.symbol, color: option.color, size: 44)
            Text(option.title).font(.headline).multilineTextAlignment(.center)
            Text(option.detail).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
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
            Label("Stavning og Mail står i listen til venstre, når de er slået til.", systemImage: "sidebar.left")
                .font(.callout).foregroundStyle(.secondary)
        }
    }
}
