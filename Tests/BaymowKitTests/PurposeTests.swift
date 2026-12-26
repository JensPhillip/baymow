import XCTest
@testable import BaymowKit
import BaymowCore

/// AP-84 og AP-87: "Hvad skal du bruge Baymow til?" – man kan vælge flere og ser kun det, der passer.
@MainActor
final class PurposeTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        let name = "PurposeTests"
        defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
    }

    private func make(alreadySetUp: Bool = false) -> PurposeSettings {
        PurposeSettings(defaults: defaults, spelling: SpellingSettings(defaults: defaults),
                        writing: WritingHelpSettings(defaults: defaults), screenText: ScreenTextSettings(defaults: defaults),
                        mail: MailReplySettings(defaults: defaults), alreadySetUp: alreadySetUp)
    }

    private func onFeatures(_ purposes: PurposeSettings) -> Set<PurposeFeature> {
        Set(PurposeFeature.allCases.filter { purposes.isOn($0) })
    }

    func testNothingChangesUntilTheUserChooses() {
        let purposes = make()
        XCTAssertTrue(purposes.purposes.isEmpty)
        XCTAssertFalse(purposes.hasChosen)
        XCTAssertEqual(onFeatures(purposes), [], "alt ekstra er slået fra, som før")
        purposes.confirm()   // "Videre" uden valg gør ingenting
        XCTAssertFalse(purposes.hasChosen)
    }

    func testStudyHasNoMail() {
        let purposes = make()
        purposes.toggle(.study)
        XCTAssertEqual(onFeatures(purposes), [.screenText, .writing, .spelling])
        XCTAssertFalse(purposes.mail.isEnabled)
        XCTAssertFalse(purposes.mail.sparringEnabled)
    }

    func testWorkOffersMailButDoesNotTurnItOn() {
        let purposes = make()
        purposes.toggle(.work)
        XCTAssertEqual(onFeatures(purposes), [.screenText, .writing, .spelling])
        XCTAssertTrue(purposes.offers(.mailReply))
        XCTAssertTrue(purposes.offers(.sparring))
    }

    func testReadOnlyTurnsEverythingExtraOff() {
        let purposes = make()
        purposes.toggle(.work)
        purposes.toggle(.readOnly)
        XCTAssertEqual(onFeatures(purposes), [])
    }

    func testStudentWithAJobGetsBoth() {
        let purposes = make()
        purposes.toggle(.study)
        purposes.toggle(.work)
        XCTAssertEqual(purposes.purposes, [.study, .work])
        XCTAssertTrue(PurposeFeature.allCases.allSatisfy(purposes.offers))
        XCTAssertTrue(purposes.offersExam(examIsOn: false))
    }

    func testRemovingWorkTurnsMailOffAndHidesIt() {
        let purposes = make()
        purposes.toggle(.work)
        purposes.set(.mailReply, true)
        purposes.set(.sparring, true)
        purposes.toggle(.study)
        XCTAssertTrue(purposes.isOn(.mailReply), "brugerens eget valg bliver stående")
        purposes.toggle(.work)
        XCTAssertEqual(purposes.purposes, [.study])
        XCTAssertEqual(onFeatures(purposes), [.screenText, .writing, .spelling])
        XCTAssertFalse(purposes.offers(.mailReply))
        XCTAssertFalse(purposes.offers(.sparring))
    }

    func testTheLastChoiceCannotBeRemoved() {
        let purposes = make()
        purposes.toggle(.school)
        purposes.toggle(.school)
        XCTAssertEqual(purposes.purposes, [.school])
    }

    func testReadOnlyIsNeverCombined() {
        let purposes = make()
        purposes.toggle(.readOnly)
        purposes.toggle(.work)
        XCTAssertEqual(purposes.purposes, [.work])
        purposes.toggle(.school)
        purposes.toggle(.readOnly)
        XCTAssertEqual(purposes.purposes, [.readOnly])
        XCTAssertEqual(onFeatures(purposes), [])
    }

    func testAddingAChoiceKeepsWhatTheUserTurnedOff() {
        let purposes = make()
        purposes.toggle(.study)
        purposes.set(.spelling, false)
        purposes.toggle(.work)
        XCTAssertFalse(purposes.isOn(.spelling), "brugeren har selv slået stavning fra")
        purposes.toggle(.study)
        XCTAssertFalse(purposes.isOn(.spelling))
        XCTAssertTrue(purposes.isOn(.screenText), "arbejde byder også på tekst fra skærmen")
    }

    // MARK: AP-87 – kun det, der passer til brugeren

    func testPupilNeverMeetsMailKeysOrInternet() {
        let purposes = make()
        purposes.toggle(.school)
        XCTAssertEqual(Set(PurposeFeature.allCases.filter(purposes.offers)), [.screenText, .writing, .spelling])
        XCTAssertFalse(PurposeFeature.allCases.filter(purposes.offers).contains(where: \.usesInternet))
        XCTAssertFalse(purposes.offersInternetSpelling)
        XCTAssertTrue(purposes.offersExam(examIsOn: false))
        XCTAssertEqual(MainPage.visibleSettingsPages(ai: false, exam: true, current: .shortcut), [.shortcut, .buttons, .voices, .exam])
    }

    func testChoosingSchoolTurnsInternetSpellingOff() {
        let purposes = make()
        purposes.toggle(.work)
        purposes.spelling.cloudEnabled = true
        purposes.spelling.level = .clarity
        purposes.toggle(.school)
        XCTAssertTrue(purposes.spelling.cloudEnabled, "arbejde er stadig valgt")
        purposes.toggle(.work)
        XCTAssertFalse(purposes.spelling.cloudEnabled)
        XCTAssertNotEqual(purposes.spelling.level, .clarity)
    }

    func testWorkDoesNotMeetExam() {
        let purposes = make()
        purposes.toggle(.work)
        XCTAssertFalse(purposes.offersExam(examIsOn: false))
        XCTAssertEqual(MainPage.visibleSettingsPages(ai: true, exam: false, current: .shortcut), [.shortcut, .buttons, .voices, .ai])
    }

    func testExamModeCanAlwaysBeTurnedOff() {
        let purposes = make()
        purposes.toggle(.work)
        XCTAssertTrue(purposes.offersExam(examIsOn: true), "slået til skal den altid kunne ses")
        XCTAssertTrue(MainPage.visibleSettingsPages(ai: false, exam: false, current: .exam).contains(.exam))
    }

    func testAFeatureThatIsOnIsNeverHidden() {
        let purposes = make()
        purposes.toggle(.school)
        purposes.mail.isEnabled = true
        XCTAssertTrue(purposes.offers(.mailReply))
    }

    func testEveryFeatureCanBeFound() {
        for feature in PurposeFeature.allCases {
            XCTAssertTrue(UsePurpose.allCases.contains { $0.offered.contains(feature) }, "\(feature) kan ikke findes")
        }
        for purpose in UsePurpose.allCases { XCTAssertTrue(purpose.features.isSubset(of: purpose.offered)) }
    }

    func testNothingIsHiddenUntilTheUserChooses() {
        let purposes = make(alreadySetUp: true)
        XCTAssertTrue(PurposeFeature.allCases.allSatisfy(purposes.offers))
        XCTAssertTrue(purposes.offersExam(examIsOn: false))
        XCTAssertTrue(purposes.offersInternetSpelling)
    }

    func testTheOldSingleChoiceIsKept() {
        defaults.set("study", forKey: "usePurpose")
        XCTAssertEqual(make().purposes, [.school], "hed Studie og skole")
        defaults.set("work", forKey: "usePurpose")
        XCTAssertEqual(make().purposes, [.work])
    }

    func testFirstChoiceDoesNotUndoAnExistingSetup() {
        let purposes = make(alreadySetUp: true)
        purposes.set(.screenText, true)
        purposes.set(.mailReply, true)
        purposes.toggle(.work)
        XCTAssertTrue(purposes.isOn(.screenText))
        XCTAssertTrue(purposes.isOn(.mailReply))
    }

    /// Alle kombinationer af kort: intet, der virker, må være skjult.
    func testNothingThatIsOnIsHiddenInAnyCombination() {
        let kort = UsePurpose.allCases
        for mask in 1..<(1 << kort.count) {
            defaults.removePersistentDomain(forName: "PurposeTests")
            let purposes = make()
            for (i, purpose) in kort.enumerated() where mask & (1 << i) != 0 && !purposes.purposes.contains(purpose) { purposes.toggle(purpose) }
            XCTAssertTrue(purposes.offersExam(examIsOn: true))
            for feature in onFeatures(purposes) { XCTAssertTrue(purposes.offers(feature)) }
            let exceptions = ExamModeSettingsPage.visibleExceptions(allowed: Set(ExamFeature.allCases), offers: purposes.offersException)
            XCTAssertEqual(exceptions, ExamFeature.allCases, "en tilladt undtagelse vises altid")
        }
    }

    func testPupilGetsNoAIExceptionsForExams() {
        let purposes = make()
        purposes.toggle(.school)
        XCTAssertEqual(ExamModeSettingsPage.visibleExceptions(allowed: [], offers: purposes.offersException), [.voiceDownload])
        purposes.toggle(.study)
        XCTAssertEqual(ExamModeSettingsPage.visibleExceptions(allowed: [], offers: purposes.offersException),
                       [.localAI, .spellingCloud, .voiceDownload])
    }

    func testUserCanAdjustAfterChoosing() {
        let purposes = make()
        purposes.toggle(.study)
        purposes.set(.screenText, false)
        purposes.set(.mailReply, true)
        XCTAssertEqual(onFeatures(purposes), [.writing, .spelling, .mailReply])
    }

    func testChoiceIsStoredInTheFeaturesOwnSettings() {
        let purposes = make()
        purposes.toggle(.study)
        purposes.confirm()
        XCTAssertTrue(purposes.hasChosen)
        // En ny opstart læser de samme indstillinger.
        XCTAssertTrue(SpellingSettings(defaults: defaults).isEnabled)
        XCTAssertTrue(ScreenTextSettings(defaults: defaults).isEnabled)
        XCTAssertFalse(MailReplySettings(defaults: defaults).isEnabled)
        let again = make()
        XCTAssertEqual(again.purposes, [.study])
        XCTAssertTrue(again.hasChosen)
    }

    func testExistingUsersAreNotAskedAndKeepTheirFeatures() {
        MailReplySettings(defaults: defaults).isEnabled = true
        let purposes = make(alreadySetUp: true)
        XCTAssertTrue(purposes.hasChosen)
        XCTAssertTrue(purposes.purposes.isEmpty)
        XCTAssertTrue(purposes.mail.isEnabled)
    }

    func testOnlyMailUsesInternet() {
        XCTAssertEqual(Set(PurposeFeature.allCases.filter(\.usesInternet)), [.mailReply, .sparring])
    }

    func testStepComesAfterVoiceAndBeforeButtons() {
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: false, hasChosenControls: false, hasRead: false), .purpose)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: false, skippedVoice: false,
                                              hasChosenPurpose: false, hasRead: false), .voice)
        XCTAssertEqual(OnboardingStep.current(hasPermission: true, hasMainVoice: true, skippedVoice: false,
                                              hasChosenPurpose: true, hasChosenControls: false, hasRead: false), .controls)
    }

    // MARK: AP-85 – siden Funktioner og skjulte sider

    func testSpellingAndMailPagesAreHiddenWhenOff() {
        XCTAssertEqual(MainPage.visibleMainPages(spelling: false, mail: false, current: .start),
                       [.start, .features, .reading, .display])
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: true, current: .start), MainPage.mainPages)
        XCTAssertEqual(MainPage.visibleMainPages(spelling: true, mail: false, current: .start),
                       [.start, .features, .reading, .display, .spelling])
    }

    func testPageStaysWhileYouAreOnIt() {
        // Slår man mail fra på siden Mail, forsvinder siden ikke under en.
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .mail).contains(.mail))
        XCTAssertTrue(MainPage.visibleMainPages(spelling: false, mail: false, current: .spelling).contains(.spelling))
    }

    func testFeaturesPageIsAMainPage() {
        XCTAssertFalse(MainPage.features.isSetting)
        XCTAssertEqual(MainPage.mainPages.prefix(2), [.start, .features])
    }

    func testExplanationIsPlainDanish() {
        XCTAssertEqual(DanishTextNormalizer.normalize(PurposeSettings.explanation), PurposeSettings.explanation)
    }
}
