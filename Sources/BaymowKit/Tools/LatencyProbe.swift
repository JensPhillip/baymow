import Foundation
import BaymowCore

/// Lydløs måling af tid fra `speak` til motoren melder, at talen er startet.
/// Køres med `Baymow --measure-latency`.
@MainActor
public enum LatencyProbe {
    public static func run() {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: "baymow.latency-probe")!)
        let apple = AppleSpeechEngine()
        apple.volume = 0
        let piper = BackendSpeechEngine(backend: PiperBackend())
        piper.volume = 0
        let catalog = VoiceCatalog(engines: [piper, apple], settings: settings)

        // Den stemme, appen selv ville vælge, plus alle hentede stemmer – også dem, der ikke er godkendt som standard.
        var voices: [Voice] = []
        for language in Language.allCases {
            if let chosen = catalog.voice(for: language) { voices.append(chosen) } else { print("\(language.rawValue): ingen stemme installeret") }
            voices += catalog.voices(for: language).filter { $0.engineID == piper.engineID && !voices.contains($0) }
        }
        for voice in voices {
            guard let engine = catalog.engine(for: voice) else { continue }
            let language = voice.language
            if voice.engineID == piper.engineID {
                piper.prepare(voice)
                RunLoop.main.run(until: Date().addingTimeInterval(1.5)) // lad modellen indlæse, som appen gør ved start
            }
            var samples: [Int] = []
            for _ in 0..<4 {
                var startedAfter: TimeInterval?
                var done = false
                let begin = Date()
                engine.speak(DanishTextNormalizer.normalize(language.sampleText), voice: voice, rate: 2.0) { event in
                    switch event {
                    case .started: startedAfter = Date().timeIntervalSince(begin)
                    case .finished, .failed: done = true
                    case .progress: break
                    }
                }
                let deadline = Date().addingTimeInterval(15)
                while !done, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
                engine.stop()
                if let startedAfter { samples.append(Int(startedAfter * 1000)) }
            }
            let list = samples.map { "\($0) ms" }.joined(separator: ", ")
            print("\(language.rawValue) · \(voice.name) (\(voice.quality.displayName)): første kald, derefter varme kald: \(list)")
        }
        measureAIVoices()
    }

    /// Freja og Søren (AP-105): hele den første sætning skal være klar, før der kommer lyd, så længden betyder noget. "Kold" er
    /// første oplæsning efter en pause, hvor modellen skal indlæses igen.
    private static func measureAIVoices() {
        let sentences = [
            "Hun cyklede hjem gennem regnen.",
            "Vi skal huske at sende ansøgningen, inden fristen udløber på fredag.",
            "Mange oplever, at en tekst bliver lettere at forstå, når den bliver læst højt i et roligt tempo, og når man selv kan følge med.",
            "Som et biprodukt frigiver planten ilt gennem bittesmå spalteåbninger på bladets underside, og det er den ilt, som mennesker og dyr indånder, når de trækker vejret hver dag, både inde og ude, sommer og vinter.",
        ]
        for voice in PlapreBackend().installedVoices() {
            for sentence in sentences {
                let backend = PlapreBackend()   // ny hver gang, så første måling er kold
                let engine = BackendSpeechEngine(backend: backend)
                engine.volume = 0
                let samples = (0..<4).map { _ -> Int in
                    var startedAfter: TimeInterval?
                    let begin = Date()
                    engine.speak(sentence, voice: voice, rate: 1) { if case .started = $0 { startedAfter = Date().timeIntervalSince(begin) } }
                    while startedAfter == nil, Date().timeIntervalSince(begin) < 15 { RunLoop.main.run(until: Date().addingTimeInterval(0.005)) }
                    engine.stop()
                    // Næste stykke er allerede ved at blive lavet; vent, så det ikke tæller med i næste måling.
                    RunLoop.main.run(until: Date().addingTimeInterval(sentence.count > 100 ? 1.5 : 0.1))
                    return Int((startedAfter ?? 15) * 1000)
                }
                backend.prepareForQuit()
                print("\(voice.name), \(sentence.count) tegn: kold \(samples[0]) ms, varm \(samples.dropFirst().sorted()[1]) ms")
            }
        }
    }
}
