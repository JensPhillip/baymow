import AppKit
import BaymowCore

/// `--capture-probe`: henter markeringen i det forreste program med samme kode som genvejen og skriver kun
/// metode, antal tegn og antal sideskift – aldrig teksten (AP-81).
@MainActor
public enum CaptureProbe {
    public static func run() -> Int32 {
        var result: Result<CapturedText, CaptureFailure>?
        Task { result = await TextCaptureService().capture() }
        let end = Date().addingTimeInterval(5)
        while result == nil, Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        switch result {
        case .success(let captured)?:
            let pageBreaks = captured.text.filter { $0 == "\u{0C}" }.count
            let controls = Set(captured.text.unicodeScalars.filter { $0.value < 32 }.map { String(format: "U+%04X", $0.value) }).sorted()
            print("\(captured.sourceAppName ?? "?"): \(captured.method), \(captured.text.count) tegn, \(pageBreaks) sideskift, styretegn: \(controls)")
            return 0
        case .failure(let failure)?: print("fejl: \(failure.notice)"); return 1
        case nil: print("intet svar"); return 2
        }
    }
}
