import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-105: Freja og Søren. Selve lyden måles med stemmetesten; her testes reglerne omkring den.
final class PlapreBackendTests: XCTestCase {
    private var root: URL!
    private var store: VoiceStore!
    private var pack: DownloadableVoice { DownloadableVoice.catalog.first { $0.engineID == PlapreBackend.engineID }! }
    private let sara = Voice(id: AppleSpeechEngine.recommendedDanishVoiceID, name: "Sara (forbedret)", language: .danish,
                             locale: "da-DK", quality: .enhanced, engineID: "apple")

    override func setUp() {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("baymow-plapre-\(UUID().uuidString)")
        store = VoiceStore(directory: root)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
        UserDefaults.standard.removeObject(forKey: ExamGate.onKey)
        UserDefaults.standard.removeObject(forKey: ExamGate.allowedKey)
    }

    /// Kun mærket, der siger, at pakken er hentet – ingen model.
    private func markInstalled() throws {
        try FileManager.default.createDirectory(at: store.directory(for: pack.id), withIntermediateDirectories: true)
        try Data().write(to: store.directory(for: pack.id).appendingPathComponent("installed"))
    }

    // MARK: Et tilvalg, der siger, hvad det er

    func testPackSaysItIsAIAndWhoMadeIt() throws {
        XCTAssertTrue(pack.isAI)
        XCTAssertEqual(pack.caution, "Kan lave flere fejl end Sara")
        XCTAssertEqual(pack.members.map(\.name), ["Freja", "Søren"])
        let credit = try XCTUnwrap(pack.credit)
        XCTAssertTrue(credit.creator.contains("syv.ai") && credit.creator.contains("Kyutai"))
        XCTAssertEqual(credit.license, "CC BY 4.0")
        XCTAssertTrue(pack.licenseNote.contains("Lavet om af Baymow"), "licensen kræver, at ændringer nævnes")
        for voice in pack.members {
            let sample = try XCTUnwrap(DownloadableVoice.sampleText(forVoiceID: voice.id))
            XCTAssertTrue(sample.contains(voice.name) && sample.contains("kunstig intelligens") && sample.contains("fejl"), "det skal også kunne høres")
        }
        XCTAssertEqual(pack.sha256.count, 64)
    }

    @MainActor
    func testAboutBaymowNamesTheMakers() {
        for name in ["syv.ai", "Kyutai", "CC BY 4.0", "lavet med AI"] { XCTAssertTrue(AboutBaymow.creditsText.contains(name), name) }
    }

    func testNothingIsThereUntilTheUserHasDownloadedIt() throws {
        let backend = PlapreBackend(store: store)
        XCTAssertEqual(backend.installedVoices(), [])
        try markInstalled()
        XCTAssertEqual(backend.installedVoices().map(\.name), ["Freja", "Søren"])
        XCTAssertFalse(backend.requiresNetwork)
    }

    @MainActor
    func testSaraStaysTheMainVoiceUntilTheUserChooses() throws {
        try markInstalled()
        let settings = SettingsStore(defaults: try XCTUnwrap(UserDefaults(suiteName: "PlapreBackendTests")))
        defer { UserDefaults.standard.removePersistentDomain(forName: "PlapreBackendTests") }
        settings.preferredVoiceIDs = [:]
        let catalog = VoiceCatalog(engines: [BackendSpeechEngine(backend: PlapreBackend(store: store), output: SilentOutput()),
                                             FixedVoices(voices: [sara])], settings: settings)
        XCTAssertEqual(catalog.voice(for: .danish)?.id, sara.id, "en hentet AI-stemme må aldrig vælge sig selv")

        settings.preferredVoiceIDs = ["da": "plapre-4-nano-freja"]
        XCTAssertEqual(catalog.voice(for: .danish)?.name, "Freja")

        // Eksamenstilstand: tilbage til Sara, og Freja igen bagefter. Valget er ikke glemt.
        UserDefaults.standard.set(true, forKey: ExamGate.onKey)
        catalog.refresh()
        XCTAssertEqual(catalog.voice(for: .danish)?.id, sara.id)
        UserDefaults.standard.set(false, forKey: ExamGate.onKey)
        catalog.refresh()
        XCTAssertEqual(catalog.voice(for: .danish)?.name, "Freja")
    }

    // MARK: Eksamen

    func testExamModeBlocksTheVoiceRightBeforeItSpeaks() throws {
        try markInstalled()
        let backend = PlapreBackend(store: store)
        let freja = try XCTUnwrap(backend.installedVoices().first)
        UserDefaults.standard.set(true, forKey: ExamGate.onKey)
        XCTAssertEqual(backend.installedVoices(), [])
        XCTAssertThrowsError(try backend.synthesize("Hej.", voice: freja, rate: 1)) {
            XCTAssertEqual($0 as? PlapreBackend.PlapreError, .blockedByExam)
        }
        UserDefaults.standard.set([ExamFeature.aiVoice.rawValue], forKey: ExamGate.allowedKey)
        XCTAssertEqual(backend.installedVoices().count, 2, "brugeren kan selv tillade dem")
        XCTAssertTrue(ExamFeature.aiVoice.usesAI)
        XCTAssertFalse(ExamFeature.aiVoice.usesInternet, "de kører på Macen")
    }

    /// Biblioteket lukker hele programmet, hvis en fil mangler. Det må en ødelagt mappe aldrig kunne udløse.
    func testMissingFilesGiveAnErrorAndNotACrash() throws {
        try markInstalled()
        let backend = PlapreBackend(store: store)
        let freja = try XCTUnwrap(backend.installedVoices().first)
        XCTAssertThrowsError(try backend.synthesize("Hej.", voice: freja, rate: 1)) {
            XCTAssertEqual($0 as? PlapreBackend.PlapreError, .modelUnavailable)
        }
    }

    func testNothingIsLoadedOnceTheAppIsQuitting() throws {
        try markInstalled()
        let backend = PlapreBackend(store: store)
        let freja = try XCTUnwrap(backend.installedVoices().first)
        backend.prepareForQuit()
        XCTAssertThrowsError(try backend.synthesize("Hej.", voice: freja, rate: 1))
    }

    // MARK: Rækkerne på siden Stemmer

    func testPackIsNotShownUntilDownloadedThenOneRowPerVoice() {
        let before = VoiceLibrary.rows(for: .danish, installed: [sara], downloadable: [pack], isDownloaded: { _ in false }, chosenID: sara.id)
        XCTAssertEqual(before.map(\.name), ["Sara (forbedret)"], "stemmer, man ikke har, vælges på hjemmesiden")
        XCTAssertFalse(before[0].isAI)

        let voices = pack.members.map {
            Voice(id: $0.id, name: $0.name, language: .danish, locale: "da-DK", quality: .neural, engineID: "plapre", isApprovedDefault: false)
        }
        let after = VoiceLibrary.rows(for: .danish, installed: voices + [sara], downloadable: [pack], isDownloaded: { _ in true }, chosenID: sara.id)
        XCTAssertEqual(after.map(\.name), ["Sara (forbedret)", "Freja", "Søren"], "Macens stemmer står øverst")
        XCTAssertTrue(after[1].isAI && after[2].isAI)
        XCTAssertEqual(after[1].details, "Lavet med AI · Kan lave flere fejl end Sara")
        XCTAssertEqual(after[2].details, after[1].details)
        XCTAssertEqual(after[1].downloadable?.id, pack.id, "begge fjernes sammen")

        let exam = VoiceLibrary.rows(for: .danish, installed: [sara], downloadable: [pack], isDownloaded: { _ in true }, chosenID: sara.id)
        XCTAssertEqual(exam.map(\.details), ["Anbefalet · Forbedret · fra macOS", "Spærret af eksamenstilstand"])
        XCTAssertTrue(exam[1].isBlockedByExam)
    }

    // MARK: Teksten til modellen

    func testTextCannotCommandTheVoice() {
        XCTAssertEqual(PlapreModel.prepared("Det var sjovt [laughs]."), "Det var sjovt laughs.")
        XCTAssertEqual(PlapreModel.prepared("Se kilde[1] og (2), side 3."), "Se kilde 1 og 2, side 3.")
        XCTAssertEqual(PlapreModel.prepared("Hun kom (og gik igen) i går."), "Hun kom (og gik igen) i går.", "rigtige parenteser bliver stående")
        XCTAssertEqual(PlapreModel.prepared("Brug <s> her."), "Brug s her.")
        XCTAssertFalse(PlapreModel.prepared("[sad] Hej")!.contains("["))
    }

    func testTextEndsCleanlyAndHasSomethingToSay() {
        XCTAssertEqual(PlapreModel.prepared("  Hej\n med   dig "), "Hej med dig.")
        XCTAssertEqual(PlapreModel.prepared("og derfor,"), "og derfor.")
        XCTAssertEqual(PlapreModel.prepared("Kommer du?"), "Kommer du?")
        XCTAssertEqual(PlapreModel.prepared("\"Ja!\""), "\"Ja!\"")
        for silent in ["", "   ", "***", "– –", "…", "[ ]"] { XCTAssertNil(PlapreModel.prepared(silent), silent) }
    }

    // MARK: Lange sætninger

    @MainActor
    func testLongSentencesAreSplitAtACommaAndNothingIsLost() {
        let long = "Kommunen har besluttet, at den gamle toldbod skal bygges om til bibliotek og kulturhus, og selv om flere af naboerne er bekymrede for støj og trafik i de smalle gader, mener borgmesteren, at byen får et samlingssted, som både børn, unge og ældre kan få glæde af i mange år fremover, hvis planen bliver gennemført."
        let pieces = BackendSpeechEngine.pieces(of: long, maxLength: 220)
        XCTAssertEqual(pieces.joined(), long)
        XCTAssertEqual(pieces.count, 2)
        XCTAssertTrue(pieces[0].hasSuffix(","))
        XCTAssertTrue(pieces.allSatisfy { $0.count > 60 && $0.count <= 220 }, "\(pieces.map(\.count))")

        let noCommas = Array(repeating: "rødgrød", count: 90).joined(separator: " ")
        let words = BackendSpeechEngine.pieces(of: noCommas, maxLength: 220)
        XCTAssertEqual(words.joined(), noCommas)
        XCTAssertTrue(words.allSatisfy { $0.count <= 220 })
        XCTAssertTrue(words.allSatisfy { $0.split(separator: " ").allSatisfy { $0 == "rødgrød" } }, "ord må ikke deles")

        let oneWord = String(repeating: "å", count: 500)
        XCTAssertEqual(BackendSpeechEngine.pieces(of: oneWord, maxLength: 220).joined(), oneWord)
    }

    @MainActor
    func testPositionsStillPointIntoTheTextAfterSplitting() {
        let text = "Kort 👩‍🏫 sætning. " + Array(repeating: "Den lange sætning har mange led, 🎈 og", count: 12).joined(separator: " ") + " så slutter den. Til sidst."
        let parts = BackendSpeechEngine.sentences(in: text, maxLength: 220)
        XCTAssertGreaterThan(parts.count, 3)
        for part in parts {
            let range = NSRange(location: part.utf16Offset, length: part.text.utf16.count)
            XCTAssertEqual((text as NSString).substring(with: range), part.text)
        }
        XCTAssertEqual(parts.map(\.text).joined(), text)
        // Uden grænse (Piper) er alt som før.
        XCTAssertEqual(BackendSpeechEngine.sentences(in: text, maxLength: nil).count, 3)
    }

    /// Hele det første stykke skal være klar, før der kommer lyd. Derfor må det ikke være langt.
    @MainActor
    func testALongFirstSentenceBeginsWithAShortPiece() {
        let long = "Mange oplever, at en tekst bliver lettere at forstå, når den bliver læst højt i et roligt tempo, og når man selv kan følge med."
        let parts = BackendSpeechEngine.sentences(in: long + " " + long, maxLength: 220)
        XCTAssertEqual(parts.map(\.text).joined(), long + " " + long)
        XCTAssertEqual(parts.count, 3, "kun den første sætning deles")
        XCTAssertEqual(parts[0].text, "Mange oplever, at en tekst bliver lettere at forstå, når den bliver læst højt i et roligt tempo,")
        XCTAssertEqual(parts[2].text, long)
        let noComma = Array(repeating: "rødgrød", count: 20).joined(separator: " ") + "."
        XCTAssertEqual(BackendSpeechEngine.sentences(in: noComma, maxLength: 220).count, 1, "uden komma deles der ikke for fartens skyld")
        XCTAssertEqual(BackendSpeechEngine.sentences(in: long, maxLength: nil).count, 1, "Piper er uændret")
    }

    // MARK: Lydstyrke

    func testLevelsNeverDistortAndFrejaIsRaised() {
        let loud: [Float] = [0, 0.1, -0.1, 0.5, -0.97, 1.3]
        for speaker in [0, 1] {
            let out = loud.withUnsafeBufferPointer { PlapreModel.levelled($0, speaker: speaker) }
            XCTAssertTrue(out.allSatisfy { abs($0) <= 0.97 })
            for (before, after) in zip(loud, out) { XCTAssertEqual(before.sign == .minus, after.sign == .minus) }
        }
        let quiet: [Float] = [0.1]
        XCTAssertEqual(quiet.withUnsafeBufferPointer { PlapreModel.levelled($0, speaker: 0) }[0], 0.18, accuracy: 0.0001)
    }
}

/// Giver et fast sæt stemmer og siger ingenting.
@MainActor
private final class FixedVoices: SpeechEngine {
    let engineID = "apple"
    let voices: [Voice]
    init(voices: [Voice]) { self.voices = voices }
    func installedVoices() -> [Voice] { voices }
    func speak(_ text: String, voice: Voice, rate: Double, onEvent: @escaping (SpeechEvent) -> Void) {}
    func pause() {}
    func resume() {}
    func stop() {}
}

@MainActor
private final class SilentOutput: PCMOutput {
    var volume: Float = 0
    var rate: Double = 1
    func enqueue(_ chunk: PCMChunk, onPlayed: @escaping () -> Void) -> Bool { true }
    func play() {}
    func pause() {}
    func stop() {}
}
