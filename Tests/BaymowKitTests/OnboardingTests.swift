import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-41: rækkefølgen i førstegangsopsætningen.
final class OnboardingTests: XCTestCase {
    func testStepsInOrder() {
        XCTAssertEqual(OnboardingStep.current(hasPermission: false, hasMainVoice: false, skippedVoice: false, hasRead: false), .permission)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: false, hasRead: false), .voice)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false, hasRead: false), .tryIt)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false, hasRead: true), .done)
    }

    func testAlreadyDoneStepsAreSkipped() {
        // En bruger, der allerede har givet adgang og har stemmen, starter ved "Prøv det".
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false, hasRead: false), .tryIt)
    }

    func testVoiceCanBeSkipped() {
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: true, hasRead: false), .tryIt)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: true, hasRead: true), .done)
    }

    func testPermissionComesFirstEvenIfEverythingElseIsDone() {
        // Uden adgang kan genvejen ikke virke, så trin 1 skal klares først.
        XCTAssertEqual(OnboardingStep.current(hasPermission: false, hasMainVoice: true, skippedVoice: false, hasRead: true), .permission)
    }

    /// AP-98: velkomsten har seks trin, alle med en forklaring på almindeligt dansk, og et klaret trin kan åbnes igen.
    @MainActor
    func testTheWholeWelcomeInOrder() throws {
        let name = "OnboardingTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = SettingsStore(defaults: defaults)
        let purposes = PurposeSettings(defaults: defaults, spelling: SpellingSettings(defaults: defaults),
                                       writing: WritingHelpSettings(defaults: defaults), screenText: ScreenTextSettings(defaults: defaults),
                                       mail: MailReplySettings(defaults: defaults), alreadySetUp: false)
        let icon = AppIconSettings(defaults: defaults)
        let model = OnboardingModel(settings: settings, catalog: VoiceCatalog(engines: [], settings: settings),
                                    sampleEngine: AppleSpeechEngine(), controls: ActionBarSettings(defaults: defaults),
                                    purposes: purposes, icon: icon)
        model.showPurposeStepForPreview()
        XCTAssertEqual(model.stepCount, "Seks")
        try checkWindow(model)
        func expect(_ step: OnboardingStep, _ start: String) {
            XCTAssertEqual(model.shownStep, step)
            let text = model.explanation(shortcut: .standard)
            XCTAssertTrue(text.hasPrefix(start), text)
            XCTAssertEqual(DanishTextNormalizer.normalize(text), text)
        }
        expect(.purpose, "Tredje trin.")
        purposes.confirm()
        expect(.controls, "Fjerde trin.")
        model.choose(ControlPreference.withoutButtons)
        expect(.icon, "Femte trin.")
        model.choose(AppIconChoice.discreet)
        XCTAssertEqual(icon.choice, .discreet)
        expect(.tryIt, "Sidste trin.")
        // "Skift" åbner et klaret trin igen, og så er man tilbage, hvor man var.
        model.reopened = .purpose
        expect(.purpose, "Tredje trin.")
        purposes.confirm()
        expect(.tryIt, "Sidste trin.")
        model.reopened = .icon
        model.choose(AppIconChoice.goose)
        XCTAssertEqual(icon.choice, .goose)
        expect(.tryIt, "Sidste trin.")
    }

    /// Vinduet må aldrig være højere end skærmen, og på en almindelig skærm skal hele trinnet kunne ses uden at rulle.
    @MainActor
    private func checkWindow(_ model: OnboardingModel) throws {
        for (space, scrolls) in [(CGFloat(850), false), (600, true)] {
            let controller = OnboardingWindowController(model: model)
            controller.prepareWindow(space: space)
            let window = try XCTUnwrap(controller.window)
            for _ in 0..<10 {
                window.contentView?.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            }
            let height = window.contentLayoutRect.height
            XCTAssertLessThanOrEqual(height, space - 40)
            XCTAssertGreaterThan(height, space - 40 - (scrolls ? 1 : 120), "vinduet skal følge indholdet")
            if !scrolls { XCTAssertLessThan(height, space - 40, "hele trinnet kan ses") }
        }
    }

    @MainActor
    func testTheWindowStaysOnTheScreen() {
        let space = NSRect(x: 0, y: 70, width: 1440, height: 800)
        func bottom(_ y: CGFloat, _ height: CGFloat) -> CGFloat {
            OnboardingWindowController.bottom(of: NSRect(x: 0, y: y, width: 600, height: height), in: space)
        }
        XCTAssertEqual(bottom(200, 500), 200, "passer den, flyttes den ikke")
        XCTAssertEqual(bottom(-40, 700), 70, "op over Dock")
        XCTAssertEqual(bottom(300, 700), 170, "ned under menulinjen")
        XCTAssertEqual(bottom(300, 900), 70)
    }

    func testSampleTextIsPlainDanish() {
        XCTAssertEqual(DanishTextNormalizer.normalize(OnboardingModel.sampleText), OnboardingModel.sampleText,
                       "eksempelteksten må ikke indeholde tal eller forkortelser, der ændres")
    }
}
