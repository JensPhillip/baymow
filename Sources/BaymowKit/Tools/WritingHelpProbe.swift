import AppKit
import BaymowCore

/// `--writing-probe <forventet sætning>`: prøver skrivehjælpen på det forreste program uden at læse op.
/// Skriver kun programmets navn, vejen (Tilgængelighed eller taster) og om sætningen passede – aldrig teksten.
/// Kun til egne testdokumenter.
@MainActor
public enum WritingHelpProbe {
    public static func run(expected: String) -> Int32 {
        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName ?? "?"
        guard let pid = app?.processIdentifier else { print("intet forreste program"); return 1 }
        var outcome = ProcessInfo.processInfo.environment["BAYMOW_PROBE_KEYS"] == nil ? WritingHelpReader.read(pid: pid) : .unavailable
        var way = "tilgængelighed"
        if outcome == .unavailable || outcome == .empty {
            way = "taster (⌥⇧↑)"
            var result: WritingHelpReader.Outcome?
            Task { result = await WritingHelpController.readWithKeys(capture: TextCaptureService()) }
            let end = Date().addingTimeInterval(5)
            while result == nil, Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
            outcome = result ?? .unavailable
        }
        switch outcome {
        case .text(let text, let isSelection):
            let sentence = isSelection ? text : WritingHelpText.lastSentence(before: text)
            let ok = sentence == expected
            print("\(name): \(way), \(isSelection ? "markering" : "før markøren"), \(text.count) tegn hentet, sætning \(ok ? "PASSER" : "PASSER IKKE (\(sentence?.count ?? 0) tegn)")")
            return ok ? 0 : 2
        case .empty: print("\(name): \(way), intet før markøren"); return 3
        case .unavailable: print("\(name): \(way), virker ikke"); return 4
        }
    }
}
