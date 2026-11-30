import AppKit
import ApplicationServices
import Carbon.HIToolbox
import NaturalLanguage
import BaymowCore

// Skrivehjælp (idé I11, AP-79): læs den sætning højt, man lige har skrevet – uden at markere noget.
// Teksten hentes fra feltet, hvor markøren står, og læses i den almindelige afspiller. Den gemmes og logges ikke.

/// Indstillingerne for skrivehjælpen. Slået fra som standard (planens afsnit 3).
@MainActor
final class WritingHelpSettings: ObservableObject {
    /// ⌃⌥L – "L" for læs det, jeg skrev.
    nonisolated static let standardShortcut = Shortcut(keyCode: UInt32(kVK_ANSI_L),
                                                       modifiers: NSEvent.ModifierFlags([.control, .option]).rawValue, keyLabel: "L")
    private let defaults: UserDefaults
    @Published var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: "writingHelpEnabled") } }
    @Published var shortcut: Shortcut {
        didSet {
            defaults.set(Int(shortcut.keyCode), forKey: "writingHelpShortcut.keyCode")
            defaults.set(Int(shortcut.modifiers), forKey: "writingHelpShortcut.modifiers")
            defaults.set(shortcut.keyLabel, forKey: "writingHelpShortcut.keyLabel")
        }
    }
    @Published var shortcutFailed = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.bool(forKey: "writingHelpEnabled")
        if defaults.object(forKey: "writingHelpShortcut.keyCode") != nil, let label = defaults.string(forKey: "writingHelpShortcut.keyLabel") {
            shortcut = Shortcut(keyCode: UInt32(defaults.integer(forKey: "writingHelpShortcut.keyCode")),
                                modifiers: UInt(defaults.integer(forKey: "writingHelpShortcut.modifiers")), keyLabel: label)
        } else {
            shortcut = Self.standardShortcut
        }
    }
}

/// Finder den sætning, der står lige før markøren.
enum WritingHelpText {
    /// Den sidste sætning i teksten før markøren – også en sætning, der ikke er skrevet færdig.
    /// Kun i det afsnit, markøren står i (eller det sidste afsnit med tekst, hvis markøren står på en tom linje).
    static func lastSentence(before text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let paragraph = trimmed.components(separatedBy: .newlines).last { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? trimmed
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = paragraph
        var last: String?
        tokenizer.enumerateTokens(in: paragraph.startIndex..<paragraph.endIndex) { range, _ in
            let sentence = paragraph[range].trimmingCharacters(in: .whitespacesAndNewlines)
            if !sentence.isEmpty { last = sentence }
            return true
        }
        return last ?? paragraph.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Højst så mange tegn før markøren hentes – nok til et langt afsnit.
    static let lookBehind = 4000
}

/// Læser teksten før markøren med Tilgængelighed. Kald aldrig på hovedtråden (synkron IPC til et andet program).
enum WritingHelpReader {
    enum Outcome: Equatable {
        /// Teksten før markøren (eller det markerede, hvis brugeren har markeret noget).
        case text(String, isSelection: Bool)
        /// Feltet blev fundet, men der står intet før markøren.
        case empty
        /// Programmet fortæller ikke, hvor markøren er.
        case unavailable
    }

    static func read(pid: pid_t) -> Outcome {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1.0)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) != .success {
            let system = AXUIElementCreateSystemWide()
            AXUIElementSetMessagingTimeout(system, 1.0)
            guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focused) == .success else {
                return .unavailable
            }
        }
        guard let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return .unavailable }
        let element = focused as! AXUIElement

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef, CFGetTypeID(rangeRef) == AXValueGetTypeID() else { return .unavailable }
        var range = CFRange()
        guard AXValueGetValue(rangeRef as! AXValue, .cfRange, &range), range.location >= 0 else { return .unavailable }

        if range.length > 0 {
            var selected: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selected) == .success,
               let text = selected as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return .text(text, isSelection: true)
            }
        }
        guard range.location > 0 else { return .empty }

        // Kun stykket før markøren; ellers hele feltet, skåret til.
        let start = max(0, range.location - WritingHelpText.lookBehind)
        var wanted = CFRange(location: start, length: range.location - start)
        if let param = AXValueCreate(.cfRange, &wanted) {
            var piece: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString, param, &piece) == .success,
               let text = piece as? String, !text.isEmpty {
                return .text(text, isSelection: false)
            }
        }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success,
              let whole = value as? String else { return .unavailable }
        let utf16 = whole.utf16
        guard range.location <= utf16.count,
              let end = utf16.index(utf16.startIndex, offsetBy: range.location, limitedBy: utf16.endIndex),
              let before = String(utf16[utf16.startIndex..<end]) else { return .unavailable }
        return before.isEmpty ? .empty : .text(String(before.suffix(WritingHelpText.lookBehind)), isSelection: false)
    }
}

/// Genvej (eller knap) → sætningen før markøren → oplæsning i den almindelige afspiller.
///
/// Fortæller programmet ikke, hvor markøren er (fx Chrome, Word), markerer Baymow afsnittet op til markøren
/// med ⌥⇧↑, henter det som en almindelig markering og sætter markøren tilbage med →. Teksten ændres ikke.
@MainActor
final class WritingHelpController {
    private let settings: WritingHelpSettings
    private let capture: TextCaptureService
    /// Starter oplæsningen; returnerer en besked, hvis den ikke kunne starte.
    private let read: (_ text: String, _ appName: String?, _ bundleID: String?) -> Notice?
    private let notify: (String) -> Void
    private let notifyNotice: (Notice) -> Void
    private var isWorking = false

    init(settings: WritingHelpSettings, capture: TextCaptureService,
         read: @escaping (String, String?, String?) -> Notice?,
         notify: @escaping (String) -> Void, notifyNotice: @escaping (Notice) -> Void) {
        self.settings = settings
        self.capture = capture
        self.read = read
        self.notify = notify
        self.notifyNotice = notifyNotice
    }

    static let nothingWritten = "Baymow fandt ingen tekst før markøren. Klik lige efter det, du har skrevet, og prøv igen."
    static let notSupported = "Baymow kan ikke se, hvad du har skrevet i dette program. Markér sætningen, og brug \"Læs op\" i stedet."

    func run() {
        guard settings.isEnabled, !isWorking else { return }
        guard TextCaptureService.hasPermission else { notifyNotice(.noPermission); return }
        guard let app = NSWorkspace.shared.frontmostApplication else { notify(Self.notSupported); return }
        isWorking = true
        let pid = app.processIdentifier
        Task {
            defer { isWorking = false }
            var outcome = await Task.detached(priority: .userInitiated) { WritingHelpReader.read(pid: pid) }.value
            // Word melder markøren i starten af dokumentet, selv når den ikke står dér: prøv derfor også tasterne,
            // når Tilgængelighed siger "intet før markøren". Står der virkelig intet, markerer tasterne intet.
            if outcome != .unavailable, case .text = outcome {} else {
                let viaKeys = await Self.readWithKeys(capture: capture)
                outcome = viaKeys == .unavailable && outcome == .empty ? .empty : viaKeys
            }
            switch outcome {
            case .text(let text, let isSelection):
                guard let sentence = isSelection ? text : WritingHelpText.lastSentence(before: text) else {
                    notify(Self.nothingWritten)
                    return
                }
                if let notice = read(sentence, app.localizedName, app.bundleIdentifier) { notifyNotice(notice) }
            case .empty:
                notify(Self.nothingWritten)
            case .unavailable:
                notify(Self.notSupported)
            }
        }
    }

    /// Reserven: markér afsnittet op til markøren, hent det, og sæt markøren tilbage, hvor den stod.
    static func readWithKeys(capture: TextCaptureService) async -> WritingHelpReader.Outcome {
        await Self.waitForModifierRelease()
        Self.post(key: CGKeyCode(kVK_UpArrow), flags: [.maskAlternate, .maskShift])
        try? await Task.sleep(nanoseconds: 80_000_000)
        guard case .success(let captured) = await capture.capture() else { return .unavailable }
        // Markeringen slutter, hvor markøren stod: → lægger markøren dér igen.
        Self.post(key: CGKeyCode(kVK_RightArrow), flags: [])
        return .text(captured.text, isSelection: false)
    }

    private static func post(key: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Venter, til brugeren har sluppet genvejens taster, så de ikke blandes med Baymows egne tastetryk.
    private static func waitForModifierRelease() async {
        let modifiers: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]
        for _ in 0..<50 {
            if CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty { return }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }
}
