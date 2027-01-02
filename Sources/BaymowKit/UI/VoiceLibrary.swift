import AppKit
import BaymowCore

/// Logikken bag stemmebiblioteket i hovedvinduet, holdt adskilt fra visningen, så den kan testes.
enum VoiceLibrary {
    enum Kind: Equatable {
        /// En af macOS' egne stemmer.
        case system
        /// En stemme, Baymow selv henter og installerer.
        case downloaded
        /// En stemme, der kører hos en tjeneste på nettet (B6: findes ikke endnu).
        case cloud

        var displayName: String {
            switch self {
            case .system: return "Systemstemme"
            case .downloaded: return "Hentet stemme"
            case .cloud: return "Cloud-stemme"
            }
        }
    }

    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let kind: Kind
        /// Fx "Anbefalet · Forbedret · fra macOS" eller "Lavet med AI · Kan lave flere fejl end Sara".
        let details: String
        /// Installeret og klar til brug (kan prøves og vælges).
        let installed: Voice?
        /// Kan hentes eller fjernes af Baymow.
        let downloadable: DownloadableVoice?
        let isChosen: Bool
        /// Bestået stemmeporten; ellers står der "Ikke anbefalet".
        let isApproved: Bool

        /// Lavet med AI (AP-105). Skal altid kunne læses ved stemmen.
        var isAI: Bool { downloadable?.isAI ?? false }
        /// Hele forklaringen, når man holder musen over linjen.
        var help: String {
            let size = downloadable.map { " Fylder \($0.sizeMB) MB." } ?? ""
            return kind.displayName + "." + size + (isAI ? " Den kan sige et forkert ord. Er det vigtigt, at alt er rigtigt, så brug Sara." : "")
        }
        /// Hentet, men spærret af eksamenstilstand.
        var isBlockedByExam = false
    }

    /// Baymows danske hovedstemme (B7). Skal hentes af brugeren i Systemindstillinger.
    static let mainDanishVoiceID = AppleSpeechEngine.recommendedDanishVoiceID

    /// Vejen i Systemindstillinger til at hente stemmer, med navnene fra macOS 26 på dansk.
    static let voiceSettingsPath = "Systemindstillinger → Tilgængelighed → Læs og tal → Systemstemme → Administrer stemmer… → Dansk"

    /// Skal vejledningen til at hente hovedstemmen vises?
    static func needsMainVoiceGuide(installed: [Voice]) -> Bool {
        !installed.contains { $0.id == mainDanishVoiceID }
    }

    /// Bibliotekets rækker for ét sprog: kun stemmer, der er på Macen. Nye stemmer tilføjes fra hjemmesiden (AP-106).
    static func rows(for language: Language, installed: [Voice], downloadable: [DownloadableVoice],
                     isDownloaded: (String) -> Bool, chosenID: String?) -> [Row] {
        // En pakke kan have flere stemmer, fx Freja og Søren. Hver stemme får sin egen række, når pakken er hentet.
        let catalogByID = Dictionary(uniqueKeysWithValues: downloadable.flatMap { pack in pack.members.map { ($0.id, pack) } })
        var rows: [Row] = installed.filter { $0.language == language }.map { voice in
            let entry = catalogByID[voice.id]
            let kind: Kind = entry == nil ? .system : .downloaded
            var parts: [String] = []
            if let note = entry?.note {
                parts = [note]
            } else {
                if voice.id == mainDanishVoiceID { parts.append("Anbefalet") } else if !voice.isApprovedDefault { parts.append("Ikke anbefalet") }
                parts.append(voice.quality.displayName)
                parts.append(entry.map { "\($0.sizeMB) MB" } ?? "fra macOS")
            }
            return Row(id: voice.id, name: voice.name, kind: kind, details: parts.joined(separator: " · "),
                       installed: voice, downloadable: entry, isChosen: voice.id == chosenID,
                       isApproved: voice.isApprovedDefault)
        }
        // Macens egne stemmer først; dem, man selv har hentet, bagefter.
        rows = rows.filter { $0.kind == .system } + rows.filter { $0.kind != .system }
        for entry in downloadable where entry.language == language && !rows.contains(where: { $0.downloadable?.id == entry.id }) {
            // En AI-stemme, der er hentet, men ikke kan bruges, er spærret af eksamenstilstand.
            guard isDownloaded(entry.id), entry.isAI else { continue }
            rows.append(Row(id: entry.id, name: entry.name, kind: .downloaded,
                            details: "Spærret af eksamenstilstand",
                            installed: nil, downloadable: entry, isChosen: false, isApproved: entry.isApprovedDefault,
                            isBlockedByExam: true))
        }
        return rows
    }

    /// Åbner "Læs og tal" i Systemindstillinger. Der findes ikke et officielt link; det første virker på macOS 26
    /// (bekræftet af brugeren 2026-11-18). Ellers åbnes Tilgængelighed, hvor vejledningen viser resten af vejen.
    @MainActor
    static func openVoiceSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.universalaccess?SpokenContent",
            "x-apple.systempreferences:com.apple.Accessibility-Settings.extension",
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) { return }
        }
    }
}
