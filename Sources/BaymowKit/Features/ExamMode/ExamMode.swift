import Foundation
import Combine

// Eksamenstilstand (AP-80, brugerens ønske 11. december 2026): spærrer al AI og alt internet i Baymow,
// undtagen de funktioner, brugeren udtrykkeligt tillader. Oplæsning, tekst fra skærmen, skrivehjælp og
// Macens almindelige stavekontrol virker stadig – de bruger hverken AI eller internet.
//
// Reglen gælder også fremtidige funktioner: hver fil, der bruger netværk eller en sprogmodel, skal spørge
// `ExamGate` lige før kaldet (håndhævet af Scripts/check.sh). En ny funktion får sin egen `ExamFeature`.

/// En funktion, der bruger AI eller internet, og som eksamenstilstand derfor spærrer.
enum ExamFeature: String, CaseIterable, Identifiable, Sendable {
    case localAI, spellingCloud, mailReply, sparring, aiVoice, voiceDownload

    var id: String { rawValue }

    var title: String {
        switch self {
        case .localAI: return "Macens egen sprogmodel"
        case .spellingCloud: return "Stavehjælp via internet"
        case .mailReply: return "Mail-svar"
        case .sparring: return "Sparring om mail"
        case .aiVoice: return "AI-stemmer"
        case .voiceDownload: return "Hent stemmer"
        }
    }

    var detail: String {
        switch self {
        case .localAI: return "AI på din Mac, der hjælper stavehjælpen. Uden den retter Macens almindelige stavekontrol."
        case .spellingCloud: return "Sender din tekst til ChatGPT eller Claude for at rette den."
        case .mailReply: return "Sender mailen til ChatGPT eller Claude og skriver et svar."
        case .sparring: return "Sender mailen til ChatGPT eller Claude, så du kan stille spørgsmål til den."
        case .aiVoice: return "Freja og Søren er lavet med AI. Uden dem læser Macens egen stemme."
        case .voiceDownload: return "Henter nye stemmer fra internettet."
        }
    }

    var symbol: String {
        switch self {
        case .localAI: return "cpu"
        case .spellingCloud: return "textformat.abc.dottedunderline"
        case .mailReply: return "envelope.fill"
        case .sparring: return "bubble.left.and.text.bubble.right.fill"
        case .aiVoice: return "person.wave.2.fill"
        case .voiceDownload: return "arrow.down.circle.fill"
        }
    }

    var usesAI: Bool { self != .voiceDownload }
    var usesInternet: Bool { self != .localAI && self != .aiVoice }
}

/// Den ene spærre, som al AI og alt internet i Baymow skal igennem. Læser indstillingerne direkte, så den kan
/// bruges fra alle tråde og ikke kan omgås af en skærm, der ikke er opdateret.
enum ExamGate {
    static let onKey = "examModeOn"
    static let allowedKey = "examModeAllowed"

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: onKey) }

    static func allowed(_ defaults: UserDefaults = .standard) -> Set<ExamFeature> {
        Set((defaults.stringArray(forKey: allowedKey) ?? []).compactMap(ExamFeature.init(rawValue:)))
    }

    /// Må funktionen bruge AI eller internet lige nu?
    static func permits(_ feature: ExamFeature, defaults: UserDefaults = .standard) -> Bool {
        !isOn(defaults) || allowed(defaults).contains(feature)
    }

    /// Beskeden, når en funktion er spærret.
    static func blockedMessage(_ feature: ExamFeature) -> String {
        "Eksamenstilstand er slået til, så \(feature.title.lowercased()) er spærret. Den kan tillades under Indstillinger → Eksamen."
    }
}

/// Indstillingerne bag siden Eksamen.
@MainActor
final class ExamModeSettings: ObservableObject {
    private let defaults: UserDefaults
    @Published var isOn: Bool { didSet { defaults.set(isOn, forKey: ExamGate.onKey) } }
    /// Funktioner, brugeren udtrykkeligt tillader under eksamen. Tom som standard.
    @Published var allowed: Set<ExamFeature> {
        didSet { defaults.set(allowed.map(\.rawValue).sorted(), forKey: ExamGate.allowedKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isOn = ExamGate.isOn(defaults)
        allowed = ExamGate.allowed(defaults)
    }

    func permits(_ feature: ExamFeature) -> Bool { !isOn || allowed.contains(feature) }
}
