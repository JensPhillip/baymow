import AppKit

/// "Om Baymow" (AP-50): version, licens og kreditering af de dele, Baymow bygger på. Se docs/LICENSER.md.
@MainActor
enum AboutBaymow {
    /// Dele, der bygges ind i appen, og deres licenser. Holdes i trit med docs/LICENSER.md.
    static let components: [(name: String, license: String)] = [
        ("sherpa-onnx", "Apache-2.0"), ("ONNX Runtime", "MIT"), ("eSpeak NG", "GPL-3.0-or-later"),
        ("piper-phonemize", "MIT"), ("uni-algo", "MIT"), ("nlohmann/json", "MIT"), ("Kaldi-komponenter", "Apache-2.0"),
        ("OpenFst", "Apache-2.0"), ("KISS FFT", "BSD-3-Clause"),
    ]

    /// Ejeren (AP-95). Samme linje som i COPYRIGHT.md og Info.plist. `make-dmg.sh --deling` tillader kun navnet på netop denne linje.
    static let copyright = "© 2026 Jens Phillip Magnussen"

    static var creditsText: String {
        var lines = [
            "Baymow læser markeret tekst højt – lokalt på din Mac.",
            "",
            copyright,
            "Fri software under GNU General Public License version 3 eller senere (GPL-3.0-or-later).",
            "Du må bruge, ændre og videregive Baymow på samme vilkår. Navnet Baymow og logoet hører ikke med.",
            "",
            "Bygger på:",
        ]
        lines += components.map { "• \($0.name) (\($0.license))" }
        lines += [
            "",
            "Stemmer: Apples systemstemmer (del af macOS) og Piper-stemmen \"talesyntese\" (træningsdata CC0), som du selv kan hente.",
            "Freja og Søren er lavet med AI af syv.ai og bygget på Pocket TTS fra Kyutai (CC BY 4.0). Baymow har lavet dem om, så de kan køre på din Mac. Du kan selv hente dem.",
        ]
        return lines.joined(separator: "\n")
    }

    /// Mappen med de fulde licenstekster (AP-89), som `Scripts/build-app.sh` lægger i appen. `nil` uden for den færdige
    /// app, fx i tests.
    static func licenseFolder(in bundle: Bundle = .main) -> URL? {
        guard let folder = bundle.resourceURL?.appendingPathComponent("Licenser", isDirectory: true),
              FileManager.default.fileExists(atPath: folder.path) else { return nil }
        return folder
    }

    /// Teksten i vinduet. Findes licensteksterne, står der et link øverst, som viser dem i Finder.
    static func credits(licenseFolder: URL?) -> NSAttributedString {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
        ]
        let credits = NSMutableAttributedString()
        if let licenseFolder {
            credits.append(NSAttributedString(string: "Vis licensteksterne", attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize), .link: licenseFolder,
            ]))
            credits.append(NSAttributedString(string: "\n\n", attributes: attributes))
        }
        credits.append(NSAttributedString(string: creditsText, attributes: attributes))
        return credits
    }

    static func show() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Baymow", .credits: credits(licenseFolder: licenseFolder()),
        ])
    }
}
