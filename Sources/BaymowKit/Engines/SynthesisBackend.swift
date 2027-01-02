import Foundation
import NaturalLanguage
import BaymowCore

public extension SpeechEngine {
    /// Teksten, som netop denne stemme skal have den: tal og forkortelser skrevet ud og motorens egne ord rettet – det
    /// samme, som kernen gør ved markeret tekst. Bruges af alt, der taler uden om kernen ("Hør"-knapper, stavehjælp).
    @MainActor func spokenText(_ text: String, language: Language = .danish) -> String {
        guard language == .danish else { return text }
        return PronunciationOverrides.apply(pronunciationOverrides(for: .danish), to: DanishTextNormalizer.normalize(text))
    }
}

/// En bid mono-lyd i intervallet -1…1.
public struct PCMChunk: Sendable {
    public let samples: [Float]
    public let sampleRate: Double

    public init(samples: [Float], sampleRate: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
    }
}

/// Laver lyd af tekst og ved intet om afspilning. Piper er en backend; cloud-tjenester og andre
/// lokale modeller bliver det også.
///
/// En ny stemmemotor er en ny type, der opfylder denne protokol, pakket ind i en
/// `BackendSpeechEngine` og registreret i `AppShell`. Kernen skal ikke ændres.
public protocol SynthesisBackend: AnyObject, Sendable {
    var backendID: String { get }
    /// `true` for cloud-tjenester. Sådan en backend må kun bruges efter brugerens udtrykkelige tilvalg.
    var requiresNetwork: Bool { get }
    func installedVoices() -> [Voice]
    /// Længste sætning i tegn, motoren kan læse i ét stykke. Længere sætninger deles, helst ved et komma. Nil = ingen grænse.
    var maxSentenceLength: Int? { get }
    /// Som `SpeechEngine.pronunciationOverrides(for:)`. Tom som standard.
    func pronunciationOverrides(for language: Language) -> [String: String]
    /// Indlæser det, stemmen skal bruge, så første sætning ikke skal vente. Må blokere.
    func prepare(_ voice: Voice)
    /// Én sætning ind, lyd ud. Må blokere; kaldes aldrig på hovedtråden.
    /// - Parameter rate: hastighedsfaktor, 1.0 = normal.
    func synthesize(_ sentence: String, voice: Voice, rate: Double) throws -> PCMChunk
}

public extension SynthesisBackend {
    var maxSentenceLength: Int? { nil }
    func pronunciationOverrides(for language: Language) -> [String: String] { [:] }
    func prepare(_ voice: Voice) {}
}

/// Det, `BackendSpeechEngine` har brug for af en lydafspiller. `PCMPlayer` er den rigtige;
/// tests bruger en falsk.
@MainActor
public protocol PCMOutput: AnyObject {
    var volume: Float { get set }
    /// Afspilningstempo, 1.0 = normalt. Ændrer ikke tonehøjden og gælder straks, også for lyd i køen.
    var rate: Double { get set }
    /// Sætter en bid i kø. `onPlayed` kaldes på hovedtråden, når bidden er afspillet til ende –
    /// men aldrig for bidder, der blev fjernet af `stop()`.
    /// - Returns: `false`, hvis lyden ikke kunne sættes i kø.
    func enqueue(_ chunk: PCMChunk, onPlayed: @escaping () -> Void) -> Bool
    func play()
    func pause()
    /// Stopper og tømmer køen.
    func stop()
}

/// Gør en `SynthesisBackend` til en `SpeechEngine`.
///
/// Teksten deles i sætninger, som syntetiseres én ad gangen på en baggrundskø og sendes til
/// afspilleren, så oplæsningen begynder, så snart første sætning er klar.
///
/// Overholder kernens regel: efter `stop()` eller et nyt `speak()` sendes ingen events fra det
/// forrige kald.
@MainActor
public final class BackendSpeechEngine: SpeechEngine {
    public var engineID: String { backend.backendID }
    /// 0…1. Sættes til 0 ved lydløse målinger.
    public var volume: Float {
        get { output.volume }
        set { output.volume = newValue }
    }

    private let backend: SynthesisBackend
    private let output: PCMOutput
    private let synthesisQueue: DispatchQueue

    /// Tilstanden for det aktuelle `speak`-kald. Erstattes ved hvert nyt kald og nulstilles ved stop.
    private final class Job {
        let handler: (SpeechEvent) -> Void
        let offsets: [Int]
        let cancellation = CancellationFlag()
        /// Holder syntesen højst `maxSentencesAhead` sætninger foran afspilningen.
        let lookahead: Lookahead
        var started = false
        var synthesisDone = false
        var enqueued = 0
        var played = 0

        init(handler: @escaping (SpeechEvent) -> Void, offsets: [Int], maxSentencesAhead: Int) {
            self.handler = handler
            self.offsets = offsets
            // Den sætning, der afspilles, plus de sætninger, der må ligge klar bagved.
            self.lookahead = Lookahead(limit: maxSentencesAhead + 1)
        }
    }

    private var job: Job?
    /// Hvor mange sætninger der højst laves til lyd forud for den, der afspilles (AP-21). Holder hukommelsen
    /// nede ved lange tekster og spilder intet arbejde (eller, for cloud-stemmer, penge), når der trykkes stop.
    public static let maxSentencesAhead = 2
    private var isPaused = false

    public init(backend: SynthesisBackend, output: PCMOutput? = nil,
                synthesisQueue: DispatchQueue = DispatchQueue(label: "baymow.synthesis", qos: .userInitiated)) {
        self.backend = backend
        self.output = output ?? PCMPlayer()
        self.synthesisQueue = synthesisQueue
    }

    public func installedVoices() -> [Voice] { backend.installedVoices() }

    public func pronunciationOverrides(for language: Language) -> [String: String] {
        backend.pronunciationOverrides(for: language)
    }

    /// Indlæser stemmen i baggrunden, så første oplæsning starter hurtigt.
    public func prepare(_ voice: Voice) {
        let backend = self.backend
        synthesisQueue.async { backend.prepare(voice) }
    }

    public func speak(_ text: String, voice: Voice, rate: Double, onEvent: @escaping (SpeechEvent) -> Void) {
        stop()
        let sentences = Self.sentences(in: text, maxLength: backend.maxSentenceLength)
        guard !sentences.isEmpty else {
            onEvent(.finished)
            return
        }
        let job = Job(handler: onEvent, offsets: sentences.map(\.utf16Offset), maxSentencesAhead: Self.maxSentencesAhead)
        // Lyden laves altid i normalt tempo; afspilleren sætter tempoet, så det kan ændres undervejs (AP-20).
        output.rate = rate
        self.job = job
        isPaused = false

        let backend = self.backend
        let cancellation = job.cancellation
        let lookahead = job.lookahead
        let lastIndex = sentences.count - 1
        synthesisQueue.async { [weak self] in
            for (index, sentence) in sentences.enumerated() {
                // Vent, til der er plads: højst `maxSentencesAhead` sætninger foran afspilningen.
                if !lookahead.acquire() { return }
                // Afbrudt? Så spild hverken tid eller (for cloud) penge på resten.
                if cancellation.isCancelled { return }
                let result = Result { try backend.synthesize(sentence.text, voice: voice, rate: 1.0) }
                if cancellation.isCancelled { return }
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        self?.receive(result, for: job, index: index, isLast: index == lastIndex)
                    }
                }
                if case .failure = result { return }
            }
        }
    }

    /// Skifter tempo med det samme – også midt i en sætning – uden at starte forfra.
    public func setRate(_ rate: Double) -> Bool {
        output.rate = rate
        return true
    }

    public func pause() {
        guard job != nil else { return }
        isPaused = true
        output.pause()
    }

    public func resume() {
        guard let job else { return }
        isPaused = false
        if job.started { output.play() }
    }

    public func stop() {
        job?.cancellation.cancel()
        job?.lookahead.cancel()
        job = nil
        isPaused = false
        output.stop()
    }

    // MARK: - Internt

    private func receive(_ result: Result<PCMChunk, Error>, for job: Job, index: Int, isLast: Bool) {
        guard self.job === job else { return }
        if isLast { job.synthesisDone = true }

        switch result {
        case .failure:
            end(job, with: .failed)
            return
        case .success(let chunk) where !chunk.samples.isEmpty:
            let queued = output.enqueue(chunk) { [weak self] in self?.chunkPlayed(job, index: index) }
            guard queued else {
                end(job, with: .failed)
                return
            }
            job.enqueued += 1
            if !job.started {
                job.started = true
                if !isPaused { output.play() }
                job.handler(.started)
            }
        case .success:
            job.lookahead.release() // En sætning uden lyd (fx kun tegn) springes over og optager ingen plads.
        }
        finishIfDone(job)
    }

    private func chunkPlayed(_ job: Job, index: Int) {
        guard self.job === job else { return }
        job.played += 1
        job.lookahead.release()
        if job.synthesisDone, job.played == job.enqueued {
            end(job, with: .finished)
        } else if index + 1 < job.offsets.count {
            job.handler(.progress(utf16Offset: job.offsets[index + 1]))
        }
    }

    /// Sidste sætning kan være tom; så afsluttes der her i stedet for i `chunkPlayed`.
    private func finishIfDone(_ job: Job) {
        guard job.synthesisDone, job.played == job.enqueued else { return }
        end(job, with: job.enqueued == 0 ? .failed : .finished)
    }

    private func end(_ job: Job, with event: SpeechEvent) {
        guard self.job === job else { return }
        job.cancellation.cancel()
        job.lookahead.cancel()
        self.job = nil
        if case .failed = event { output.stop() }
        job.handler(event)
    }

    /// Sætninger med deres UTF-16-startposition i teksten. Med `maxLength` deles de længste i flere stykker, og en lang
    /// første sætning begynder med et kort stykke, så lyden kommer hurtigt, mens resten laves bagved.
    static func sentences(in text: String, maxLength: Int? = nil) -> [(text: String, utf16Offset: Int)] {
        let whole = sentences(in: text)
        guard let maxLength else { return whole }
        return whole.enumerated().flatMap { index, sentence -> [(text: String, utf16Offset: Int)] in
            var offset = sentence.utf16Offset
            let opening = index == 0 ? shortOpening(of: sentence.text, maxLength: maxLength / 2) : ""
            let rest = pieces(of: String(sentence.text.dropFirst(opening.count)), maxLength: maxLength)
            return ((opening.isEmpty ? [] : [opening]) + rest).map { piece in
                defer { offset += piece.utf16.count }
                return (piece, offset)
            }
        }
    }

    /// Begyndelsen af en lang sætning, til og med et komma eller lignende. Tom, hvis sætningen er kort, eller der ikke er et
    /// godt sted at dele den; midt i et led deles der aldrig for fartens skyld.
    static func shortOpening(of sentence: String, maxLength: Int) -> String {
        guard sentence.count > maxLength else { return "" }
        let window = sentence.prefix(maxLength)
        let earliest = window.index(window.startIndex, offsetBy: maxLength / 4)
        let cut = window.indices.last { $0 >= earliest && ",;:–—".contains(sentence[$0]) && sentence[sentence.index(after: $0)].isWhitespace }
        return cut.map { String(sentence[...$0]) } ?? ""
    }

    /// Deler en lang sætning i omtrent lige lange stykker: efter et komma, semikolon, kolon eller en tankestreg, ellers
    /// ved et mellemrum. Intet tegn går tabt.
    static func pieces(of sentence: String, maxLength: Int) -> [String] {
        var result: [String] = []
        var rest = Substring(sentence)
        while rest.count > maxLength {
            let parts = (rest.count + maxLength - 1) / maxLength
            // Lidt længere end gennemsnittet, så der er noget at vælge imellem, og det sidste stykke ikke bliver meget kort.
            let window = rest.prefix(min(maxLength, rest.count / parts + maxLength / 5))
            let earliest = window.index(window.startIndex, offsetBy: window.count / 4)
            let candidates = window.indices.filter { $0 >= earliest && rest.index(after: $0) < rest.endIndex }
            let cut = candidates.last { ",;:–—".contains(rest[$0]) && rest[rest.index(after: $0)].isWhitespace }
                ?? candidates.last { rest[$0].isWhitespace } ?? window.index(before: window.endIndex)
            let end = rest.index(after: cut)
            result.append(String(rest[..<end]))
            rest = rest[end...]
        }
        if !rest.isEmpty { result.append(String(rest)) }
        return result
    }

    private static func sentences(in text: String) -> [(text: String, utf16Offset: Int)] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        var result: [(String, Int)] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let sentence = String(text[range])
            if !sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                result.append((sentence, text.utf16.distance(from: text.utf16.startIndex, to: range.lowerBound)))
            }
            return true
        }
        return result
    }
}

/// Trådsikkert flag, som baggrundssyntesen tjekker mellem sætninger.
final class CancellationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock(); defer { lock.unlock() }
        cancelled = true
    }
}

/// Tæller for, hvor mange sætninger der er lavet til lyd, men ikke afspillet endnu. Syntesen venter i `acquire`,
/// når grænsen er nået, og vækkes, når en sætning er afspillet, eller oplæsningen stoppes.
final class Lookahead: @unchecked Sendable {
    private let condition = NSCondition()
    private let limit: Int
    private var inFlight = 0
    private var cancelled = false

    init(limit: Int) { self.limit = limit }

    /// Venter på plads til én sætning mere. Returnerer `false`, hvis oplæsningen er stoppet imens.
    func acquire() -> Bool {
        condition.lock(); defer { condition.unlock() }
        while inFlight >= limit && !cancelled { condition.wait() }
        guard !cancelled else { return false }
        inFlight += 1
        return true
    }

    /// En sætning er afspillet (eller sprunget over); giv plads til den næste.
    func release() {
        condition.lock(); defer { condition.unlock() }
        inFlight = max(0, inFlight - 1)
        condition.signal()
    }

    func cancel() {
        condition.lock(); defer { condition.unlock() }
        cancelled = true
        condition.broadcast()
    }
}
