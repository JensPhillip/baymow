import SwiftUI
import XCTest
@testable import BaymowKit

/// AP-97 og AP-98: den enkle gås er Baymows ikon, og man kan vælge den store gås eller et diskret ikon i stedet.
@MainActor
final class AppIconTests: XCTestCase {
    private var defaults: UserDefaults!
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: "AppIconTests"))
        defaults.removePersistentDomain(forName: "AppIconTests")
    }

    override func tearDown() async throws { defaults.removePersistentDomain(forName: "AppIconTests") }

    // MARK: Valget

    func testTheGooseIsTheStandard() {
        XCTAssertEqual(AppIconSettings(defaults: defaults).choice, .goose)
        defaults.set("noget andet", forKey: AppIconSettings.key)
        XCTAssertEqual(AppIconSettings(defaults: defaults).choice, .goose)
    }

    func testTheChoiceIsRemembered() {
        for choice in AppIconChoice.allCases.reversed() {
            AppIconSettings(defaults: defaults).choose(choice)
            XCTAssertEqual(AppIconSettings(defaults: defaults).choice, choice)
        }
    }

    /// Brugerens ønske 27. december 2026: Baymow vælger ikke for nogen.
    func testOnlyTheUserChoosesTheIcon() {
        let icon = AppIconSettings(defaults: defaults)
        XCTAssertFalse(icon.hasChosen)
        let purposes = PurposeSettings(defaults: defaults, spelling: SpellingSettings(defaults: defaults),
                                       writing: WritingHelpSettings(defaults: defaults), screenText: ScreenTextSettings(defaults: defaults),
                                       mail: MailReplySettings(defaults: defaults), alreadySetUp: false)
        for example in UsePurpose.allCases {
            purposes.use(example)
            XCTAssertEqual(icon.choice, .goose)
            XCTAssertFalse(AppIconSettings(defaults: defaults).hasChosen)
        }
        icon.choose(.goose)
        XCTAssertTrue(icon.hasChosen, "gåsen er også et valg")
        XCTAssertTrue(AppIconSettings(defaults: defaults).hasChosen)
    }

    func testTheIconHasItsOwnStepAfterTheButtons() {
        func step(controls: Bool, icon: Bool) -> OnboardingStep {
            OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false, hasChosenControls: controls,
                                   hasChosenIcon: icon, hasRead: false)
        }
        XCTAssertEqual(step(controls: false, icon: false), .controls)
        XCTAssertEqual(step(controls: true, icon: false), .icon)
        XCTAssertEqual(step(controls: true, icon: true), .tryIt)
    }

    // MARK: Billederne

    func testMenuBarImagesFollowTheMacsColours() throws {
        var pictures: [AppIconChoice: Data] = [:]
        for choice in AppIconChoice.allCases {
            let image = choice.menuBarImage
            XCTAssertTrue(image.isTemplate, "macOS skal selv kunne gøre det sort eller hvidt")
            XCTAssertEqual(image.size, NSSize(width: 18, height: 18))
            XCTAssertEqual(image.accessibilityDescription, "Baymow")
            pictures[choice] = try XCTUnwrap(IconTool.bitmap(image, pixels: 36)?.tiffRepresentation)
        }
        XCTAssertNotEqual(pictures[.goose], pictures[.discreet])
        XCTAssertEqual(pictures[.goose], pictures[.bigGoose], "den store gås kan ikke ses i 18 punkter")
    }

    func testOnlyOtherIconsReplaceTheAppsOwnInTheDock() throws {
        XCTAssertNil(AppIconChoice.goose.dockImage)
        let others = try [AppIconChoice.bigGoose, .discreet].map { try XCTUnwrap(IconTool.bitmap(XCTUnwrap($0.dockImage), pixels: 64)) }
        XCTAssertNotEqual(others[0].tiffRepresentation, others[1].tiffRepresentation)
    }

    /// Den store gås går ud til kanten forneden, men aldrig uden for pladen.
    func testTheBigGooseStaysOnItsPlate() throws {
        let side = 256
        let big = try XCTUnwrap(IconTool.bitmap(AppIconChoice.bigGoose.appImage(side: CGFloat(side)), pixels: side))
        let small = try XCTUnwrap(IconTool.bitmap(AppIconChoice.goose.appImage(side: CGFloat(side)), pixels: side))
        for x in stride(from: 0, to: side, by: 3) {
            for y in stride(from: 0, to: side, by: 3) {
                let a = try XCTUnwrap(big.colorAt(x: x, y: y)).alphaComponent, b = try XCTUnwrap(small.colorAt(x: x, y: y)).alphaComponent
                XCTAssertEqual(a, b, accuracy: 0.05, "\(x), \(y)")
            }
        }
        let neck = try XCTUnwrap(big.colorAt(x: side / 2, y: 228))
        XCTAssertLessThan(neck.redComponent, 0.3, "halsen når ned til kanten")
    }

    /// Programmets ikon er en fil. Den skal vise den samme gås som tegningen i koden.
    func testTheAppsIconFileMatchesTheDrawing() throws {
        let info = try XCTUnwrap(NSDictionary(contentsOf: root.appendingPathComponent("Resources/Info.plist")))
        XCTAssertEqual(info["CFBundleIconFile"] as? String, "Baymow")
        let file = try XCTUnwrap(NSImage(contentsOf: root.appendingPathComponent("Resources/Baymow.icns")))
        XCTAssertEqual(Set(file.representations.map(\.pixelsWide)), [16, 32, 64, 128, 256, 512, 1024])
        let side = 256
        let saved = try XCTUnwrap(IconTool.bitmap(file, pixels: side))
        let drawn = try XCTUnwrap(IconTool.bitmap(AppIconChoice.goose.appImage(side: CGFloat(side)), pixels: side))
        var different = 0
        for x in stride(from: 0, to: side, by: 4) {
            for y in stride(from: 0, to: side, by: 4) {
                let a = try XCTUnwrap(saved.colorAt(x: x, y: y)), b = try XCTUnwrap(drawn.colorAt(x: x, y: y))
                let gap = [a.redComponent - b.redComponent, a.greenComponent - b.greenComponent, a.blueComponent - b.blueComponent,
                           a.alphaComponent - b.alphaComponent].map(abs).max() ?? 0
                if gap > 0.1 { different += 1 }
            }
        }
        XCTAssertLessThan(different, 40, "Tegningen er ændret. Kør Scripts/lav-ikon.sh")
    }

    /// Gåsen er ikke under GPL. Det skal stå i filen, så ingen er i tvivl.
    func testTheGooseFileSaysItIsNotUnderTheLicense() throws {
        let source = try String(contentsOf: root.appendingPathComponent("Sources/BaymowKit/Features/AppIcon/GooseLogo.swift"), encoding: .utf8)
        XCTAssertTrue(source.contains(AboutBaymow.copyright))
        XCTAssertTrue(source.contains("**ikke** udgivet under GPL"))
    }
}
