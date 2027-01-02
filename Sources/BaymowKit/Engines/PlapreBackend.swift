import Foundation
import CSherpaOnnx
import BaymowCore

/// Den indlæste model bag Freja og Søren (Plapre 4 nano, AP-105). Begge stemmer ligger i samme model.
/// Filerne er lavet med `tools/plapre4/omlaeg.py`.
final class PlapreModel: @unchecked Sendable {
    static let files = ["lm_flow.onnx", "lm_main.int8.onnx", "encoder.onnx", "decoder.onnx", "text_conditioner.onnx",
                        "vocab.json", "token_scores.json"]
    /// Modellen er lavet til stykker på højst 220 tegn. Længere sætninger deles af `BackendSpeechEngine`.
    static let maxCharacters = 220

    private let tts: OpaquePointer
    private let lock = NSLock()
    let sampleRate: Double

    init?(directory: URL) {
        let paths = Self.files.map { directory.appendingPathComponent($0).path }
        // Biblioteket lukker hele programmet, hvis en af filerne mangler. Derfor ser vi efter først.
        guard paths.allSatisfy({ FileManager.default.isReadableFile(atPath: $0) }) else { return nil }
        let strings = (paths + ["cpu"]).map { strdup($0) }
        defer { strings.forEach { free($0) } }

        var config = SherpaOnnxOfflineTtsConfig()
        memset(&config, 0, MemoryLayout<SherpaOnnxOfflineTtsConfig>.size)
        config.model.pocket.lm_flow = UnsafePointer(strings[0])
        config.model.pocket.lm_main = UnsafePointer(strings[1])
        config.model.pocket.encoder = UnsafePointer(strings[2])
        config.model.pocket.decoder = UnsafePointer(strings[3])
        config.model.pocket.text_conditioner = UnsafePointer(strings[4])
        config.model.pocket.vocab_json = UnsafePointer(strings[5])
        config.model.pocket.token_scores_json = UnsafePointer(strings[6])
        config.model.provider = UnsafePointer(strings[7])
        config.model.num_threads = 2
        guard let created = SherpaOnnxCreateOfflineTts(&config) else { return nil }
        tts = created
        sampleRate = Double(SherpaOnnxOfflineTtsSampleRate(created))
    }

    deinit { SherpaOnnxDestroyOfflineTts(tts) }

    /// Venter, til en igangværende sætning er færdig (højst 3 sekunder), og laver aldrig flere.
    func finishForGood() { _ = lock.lock(before: Date().addingTimeInterval(3)) }

    /// - Parameter speaker: 0 er Freja, 1 er Søren. Modellen læser det som "referencelydens" ene prøve.
    func synthesize(_ text: String, speaker: Int) -> [Float] {
        guard let text = Self.prepared(text) else { return [] }
        // Fast seed: samme sætning lyder ens hver gang, så det, stemmetesten måler, også er det, brugeren hører.
        // Loftet over længden stopper modellen, hvis den en dag ikke selv finder slutningen (12,5 billeder i sekundet).
        let maxFrames = Int((Double(text.count) / 6 + 3) * 12.5)
        let extra = "{\"temperature\": 0.3, \"frames_after_eos\": 0, \"min_char_in_sentence\": 400, \"max_char_in_sentence\": 400, \"max_frames\": \(maxFrames), \"seed\": 1}"
        var reference = Float(speaker)

        // Afspilleren, "Hør"-knapperne og stavehjælpen deler modellen; én ad gangen.
        lock.lock(); defer { lock.unlock() }
        let audio = extra.withCString { extra in
            withUnsafePointer(to: &reference) { reference in
                var config = SherpaOnnxGenerationConfig()
                memset(&config, 0, MemoryLayout<SherpaOnnxGenerationConfig>.size)
                config.silence_scale = 1
                config.speed = 1
                config.reference_audio = reference
                config.reference_audio_len = 1
                config.reference_sample_rate = Int32(sampleRate)
                config.num_steps = 1
                config.extra = extra
                return SherpaOnnxOfflineTtsGenerateWithConfig(tts, text, &config, nil, nil)
            }
        }
        guard let audio else { return [] }
        defer { SherpaOnnxDestroyOfflineTtsGeneratedAudio(audio) }
        guard audio.pointee.n > 0, let samples = audio.pointee.samples else { return [] }
        return Self.levelled(UnsafeBufferPointer(start: samples, count: Int(audio.pointee.n)), speaker: speaker)
    }

    /// Teksten, som modellen skal have den, eller nil, hvis der ikke er noget at sige.
    ///
    /// Modellen opfatter fx "[laughs]" og "[sad]" som ordrer og "<s>" som et styretegn. Står det i brugerens tekst, skal
    /// det ikke kunne få stemmen til at grine; derfor fjernes klammerne. En parentes om ét ord, fx "(2)", læser modellen
    /// forkert ("tog"), men uden parentesen læses den rigtigt (målt 2. januar 2027).
    static func prepared(_ sentence: String) -> String? {
        let plain = sentence.replacingOccurrences(of: "[\\[\\]<>]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\(([^\\s()]+)\\)", with: " $1 ", options: .regularExpression)
        var text = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: " +([.,;:!?…])", with: "$1", options: .regularExpression)
        // Uden et ord finder modellen selv på noget.
        guard text.contains(where: { $0.isLetter || $0.isNumber }) else { return nil }
        // Uden et sluttegn ved modellen ikke, hvornår den er færdig.
        let withoutQuotes = text.reversed().first { !"\"'”»)".contains($0) }
        if let last = withoutQuotes, !".!?…".contains(last) {
            while let end = text.last, ",;:-–— ".contains(end) { text.removeLast() }
            text += "."
        }
        return text
    }

    /// Freja er lavet halvt så høj som Søren og Sara. Her løftes hun, så man ikke skal skrue op, når man skifter stemme.
    /// De få toppe over 0,7 (under 0,1 % af lyden) bøjes blødt af, så intet når over 0,97 og skratter.
    static func levelled(_ samples: UnsafeBufferPointer<Float>, speaker: Int) -> [Float] {
        let gain: Float = speaker == 0 ? 1.8 : 0.9
        let knee: Float = 0.7, room: Float = 0.27
        return samples.map { sample in
            let value = sample * gain
            let size = abs(value)
            return size <= knee ? value : (value < 0 ? -1 : 1) * (knee + room * tanh((size - knee) / room))
        }
    }
}

/// Freja og Søren (Plapre 4 nano fra syv.ai) som backend. Et tilvalg, brugeren selv henter; aldrig valgt automatisk.
///
/// Stemmerne er lavet med AI og følger derfor eksamenstilstand: er de spærret, findes de ikke for resten af appen, og
/// oplæsningen går tilbage til Macens egen stemme.
public final class PlapreBackend: SynthesisBackend, @unchecked Sendable {
    public static let engineID = "plapre"
    public let backendID = PlapreBackend.engineID
    public let requiresNetwork = false
    public let maxSentenceLength: Int? = PlapreModel.maxCharacters

    private let store: VoiceStore
    private let lock = NSLock()
    private var model: PlapreModel?
    /// Modellen fylder op mod 500 MB i hukommelsen og indlæses på ca. 0,3 s. Derfor lukkes den ned, når den ikke har
    /// været brugt i så mange sekunder, og den indlæses ikke på forhånd, når appen starter.
    private let idleUnloadAfter: TimeInterval
    private var unloadWork: DispatchWorkItem?
    private var isQuitting = false
    private weak var latest: PlapreModel?

    public init(store: VoiceStore = VoiceStore(), idleUnloadAfter: TimeInterval = 60) {
        self.store = store
        self.idleUnloadAfter = idleUnloadAfter
    }

    private var pack: DownloadableVoice? { store.installed().first { $0.engineID == backendID } }

    public func installedVoices() -> [Voice] {
        guard ExamGate.permits(.aiVoice), let pack else { return [] }
        return pack.members.map {
            Voice(id: $0.id, name: $0.name, language: pack.language, locale: pack.locale, quality: .neural, engineID: backendID,
                  isApprovedDefault: pack.isApprovedDefault)
        }
    }

    public func prepare(_ voice: Voice) {
        guard ExamGate.permits(.aiVoice) else { return }
        _ = loadedModel()
        scheduleIdleUnload()
    }

    public func synthesize(_ sentence: String, voice: Voice, rate: Double) throws -> PCMChunk {
        guard ExamGate.permits(.aiVoice) else { throw PlapreError.blockedByExam }
        guard let pack, let speaker = pack.members.firstIndex(where: { $0.id == voice.id }), let model = loadedModel() else {
            throw PlapreError.modelUnavailable
        }
        let chunk = PCMChunk(samples: model.synthesize(sentence, speaker: speaker), sampleRate: model.sampleRate)
        scheduleIdleUnload()
        return chunk
    }

    /// Kaldes, lige før Baymow lukker. Lukker programmet, mens modellen regner på en sætning, rydder biblioteket op under
    /// fødderne på den, og Baymow "lukkede uventet" (genskabt 2. januar 2027 med `--quit-selftest`).
    public func prepareForQuit() {
        lock.lock()
        isQuitting = true
        let current = model
        lock.unlock()
        current?.finishForGood()
    }

    /// Frigiver modellen, fx når stemmerne fjernes.
    public func unload() {
        lock.lock(); defer { lock.unlock() }
        unloadWork?.cancel()
        model = nil
    }

    private func loadedModel() -> PlapreModel? {
        lock.lock(); defer { lock.unlock() }
        if model == nil, !isQuitting, let pack {
            model = PlapreModel(directory: store.directory(for: pack.id))
            latest = model
        }
        return model
    }

    /// Om modellen fylder i hukommelsen lige nu, også hvis det kun er en sidste sætning, der er ved at blive færdig.
    var holdsModel: Bool {
        lock.lock(); defer { lock.unlock() }
        return latest != nil
    }

    private func scheduleIdleUnload() {
        lock.lock(); defer { lock.unlock() }
        unloadWork?.cancel()
        // En igangværende syntese har sin egen reference til modellen og påvirkes ikke.
        let work = DispatchWorkItem { [weak self] in self?.unload() }
        unloadWork = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + idleUnloadAfter, execute: work)
    }

    enum PlapreError: Error, Equatable { case modelUnavailable, blockedByExam }
}
