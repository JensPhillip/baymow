import SwiftUI

/// Flere stemmer fra hjemmesiden (AP-106). På baymow.com/stemmer trykker man "Tilføj til Baymow". Linket åbner Baymow, som spørger,
/// før noget bliver hentet. Appen viser ikke selv stemmer, man ikke har.
///
/// Et link kan komme fra en hvilken som helst side. Derfor bærer det kun navnet på en stemme, som skal stå i appens egen liste;
/// adresse og kontrolsum kommer altid fra listen, aldrig fra linket.
enum VoiceLink {
    static let website = URL(string: "https://baymow.com/stemmer")!
    static let newestBaymow = URL(string: "https://baymow.com/hent")!

    enum Offer: Equatable {
        case pack(DownloadableVoice)
        /// Linket er fra en nyere side, end denne Baymow kender.
        case unknown
    }

    /// `baymow://stemme/<id>`. Nil = linket er ikke til stemmer, og der skal intet ske.
    static func offer(for url: URL, catalog: [DownloadableVoice] = DownloadableVoice.catalog) -> Offer? {
        guard url.scheme?.lowercased() == "baymow", url.host?.lowercased() == "stemme" else { return nil }
        let id = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return catalog.first { $0.id == id }.map(Offer.pack) ?? .unknown
    }

    enum Phase: Equatable {
        case ask, downloading(Double), failed(String), ready, blockedByExam, unknown
    }

    static func phase(of offer: Offer, isInstalled: Bool, progress: Double?, error: String?,
                      permits: (ExamFeature) -> Bool = { ExamGate.permits($0) }) -> Phase {
        guard case .pack(let pack) = offer else { return .unknown }
        if let progress { return .downloading(progress) }
        if isInstalled { return pack.isAI && !permits(.aiVoice) ? .blockedByExam : .ready }
        if !permits(.voiceDownload) { return .blockedByExam }
        return error.map(Phase.failed) ?? .ask
    }
}

/// Kortet øverst på siden Stemmer, når man kommer fra hjemmesiden: spørger, henter og siger til, når stemmen er klar.
struct VoiceOfferCard: View {
    let offer: VoiceLink.Offer
    @ObservedObject var model: MainWindowModel
    @ObservedObject var downloader: ModelDownloader

    private var pack: DownloadableVoice? {
        if case .pack(let pack) = offer { return pack }
        return nil
    }

    private var phase: VoiceLink.Phase {
        VoiceLink.phase(of: offer, isInstalled: pack.map(downloader.isInstalled) ?? false,
                        progress: pack.flatMap { downloader.progress[$0.id] }, error: pack.flatMap { downloader.errors[$0.id] })
    }

    private var title: String {
        let name = pack?.name ?? ""
        switch phase {
        case .ask, .failed: return "Tilføj \(name)?"
        case .downloading: return "Henter \(name) …"
        case .ready: return "\(name) er klar"
        case .blockedByExam: return "Spærret af eksamenstilstand"
        case .unknown: return "Baymow kender ikke stemmen"
        }
    }

    private var text: String {
        switch phase {
        case .ask: return ["Filen fylder \(pack?.sizeMB ?? 0) MB", pack?.isAI == true ? "Lavet med AI" : nil, pack?.caution].compactMap { $0 }.joined(separator: ". ") + "."
        case .downloading: return "Du kan bruge Baymow imens."
        case .failed(let message): return message
        case .ready: return pack.map { $0.members.count > 1 } == true ? "Tryk Vælg ved den, du vil bruge." : "Tryk Vælg for at bruge den."
        case .blockedByExam: return "Slå eksamenstilstand fra, og prøv igen."
        case .unknown: return "Hent den nyeste Baymow, og prøv igen."
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: phase == .ready ? "checkmark" : phase == .blockedByExam ? "lock.fill" : "person.wave.2.fill", color: .green, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if case .downloading(let fraction) = phase { ProgressView(value: fraction).accessibilityLabel(title) }
            }
            Spacer()
            Button { model.speakHelp("\(title) \(text)", id: "voice-offer") } label: {
                Image(systemName: model.playing == "voice-offer" ? "stop.fill" : "speaker.wave.2.fill")
            }
            .help(model.playing == "voice-offer" ? "Stop" : "Hør")
            .accessibilityLabel(model.playing == "voice-offer" ? "Stop" : "Hør")
            switch phase {
            case .ask, .failed:
                Button("Nej tak") { model.voiceOffer = nil }
                Button(phase == .ask ? "Tilføj" : "Prøv igen") { if let pack { downloader.download(pack) } }
                    .buttonStyle(.borderedProminent)
            case .downloading:
                EmptyView()
            case .ready, .blockedByExam:
                Button("OK") { model.voiceOffer = nil }
            case .unknown:
                Button("Luk") { model.voiceOffer = nil }
                Link("Hent Baymow", destination: VoiceLink.newestBaymow)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }
}
