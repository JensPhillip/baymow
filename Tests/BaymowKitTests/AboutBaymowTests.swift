import XCTest
@testable import BaymowKit

/// AP-50: "Om Baymow" nævner licensen og alle indbyggede dele, og stemmer overens med docs/LICENSER.md.
@MainActor
final class AboutBaymowTests: XCTestCase {
    func testCreditsNameLicenseAndEveryComponent() {
        let text = AboutBaymow.creditsText
        XCTAssertTrue(text.contains("GPL-3.0-or-later"))
        for component in AboutBaymow.components {
            XCTAssertTrue(text.contains(component.name), component.name)
        }
    }

    func testComponentsMatchTheLicenceDocument() throws {
        let doc = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("docs/LICENSER.md")
        let text = try String(contentsOf: doc, encoding: .utf8)
        for component in AboutBaymow.components {
            XCTAssertTrue(text.contains(component.name), "\(component.name) mangler i docs/LICENSER.md")
            XCTAssertTrue(text.contains(component.license), "\(component.license) mangler i docs/LICENSER.md")
        }
    }

    /// AP-95: ejeren står det samme i appen, i dens oplysninger og i COPYRIGHT.md, og navn og logo holdes uden for licensen.
    func testOwnerIsNamedTheSameEverywhere() throws {
        XCTAssertTrue(AboutBaymow.creditsText.contains(AboutBaymow.copyright))
        XCTAssertTrue(AboutBaymow.creditsText.contains("Navnet Baymow og logoet hører ikke med."))
        for file in ["COPYRIGHT.md", "README.md", "Resources/Info.plist", "site/index.html"] {
            let text = try String(contentsOf: project.appendingPathComponent(file), encoding: .utf8)
            XCTAssertTrue(text.contains(AboutBaymow.copyright), file)
        }
    }

    // MARK: Licensteksterne i appen (AP-89)

    private var project: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    /// Hver indbygget del står i oversigten med sin licens og mindst én tekst, og hver tekst i mappen står i oversigten.
    func testEveryComponentHasItsLicenceText() throws {
        let folder = project.appendingPathComponent("Resources/Licenser")
        let overview = try String(contentsOf: folder.appendingPathComponent("Oversigt.txt"), encoding: .utf8)
        for component in AboutBaymow.components {
            let line = try XCTUnwrap(overview.components(separatedBy: "\n").first { $0.hasPrefix(component.name) },
                                     "\(component.name) mangler i Oversigt.txt")
            XCTAssertTrue(line.contains(component.license), component.name)
            let files = line.split(separator: " ").map(String.init).filter { $0.hasSuffix(".txt") }
            XCTAssertFalse(files.isEmpty, "\(component.name) har ingen licenstekst")
            for file in files {
                let text = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
                XCTAssertGreaterThan(text.count, 500, file)
            }
        }
        for file in try FileManager.default.contentsOfDirectory(atPath: folder.path) where file.hasSuffix(".txt") && file != "Oversigt.txt" {
            XCTAssertTrue(overview.contains(file), "\(file) står ikke i Oversigt.txt")
        }
    }

    func testLicenceTextsAreTheOriginals() throws {
        func data(_ path: String) throws -> Data { try Data(contentsOf: project.appendingPathComponent(path)) }
        XCTAssertEqual(try data("Resources/Licenser/GPL-3.0.txt"), try data("LICENSE"))
        XCTAssertEqual(try data("Resources/Licenser/Apache-2.0.txt"), try data("Vendor/sherpa-onnx/LICENSE"))
    }

    func testAboutLinksToTheLicenceTextsOnlyWhenTheyExist() {
        let folder = project.appendingPathComponent("Resources/Licenser", isDirectory: true)
        let linked = AboutBaymow.credits(licenseFolder: folder)
        XCTAssertEqual(linked.attribute(.link, at: 0, effectiveRange: nil) as? URL, folder)
        XCTAssertTrue(linked.string.hasSuffix(AboutBaymow.creditsText))
        XCTAssertEqual(AboutBaymow.credits(licenseFolder: nil).string, AboutBaymow.creditsText)
        XCTAssertNil(AboutBaymow.licenseFolder(in: Bundle(for: Self.self)))
    }
}
