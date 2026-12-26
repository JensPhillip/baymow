import XCTest
@testable import BaymowKit
import BaymowCore

final class PronunciationOverridesTests: XCTestCase {
    private let list = ["chrome": "krovm", "cloud": "klawd", "login": "log in", "smartphone": "smartfon", "like": "lajk"]

    func testReplacesWholeWordsRegardlessOfCase() {
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "Åbn Chrome og gem i cloud."), "Åbn krovm og gem i klawd.")
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "CHROME"), "krovm")
    }

    func testKeepsEndings() {
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "Chromes faner"), "krovms faner")
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "clouden er nede"), "klawden er nede")
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "Chrome's menu"), "krovms menu")
    }

    func testWorksInsideHyphenatedCompounds() {
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "et cloud-valg"), "et klawd-valg")
    }

    func testDoesNotTouchOtherWords() {
        // "likelihood", "cloudy" og "chromosom" indeholder ordene, men er andre ord.
        let text = "likelihood, cloudy, chromosom og unlike"
        XCTAssertEqual(PronunciationOverrides.apply(list, to: text), text)
        XCTAssertEqual(PronunciationOverrides.apply(list, to: "Helt almindelig dansk tekst."), "Helt almindelig dansk tekst.")
    }

    func testEmptyListChangesNothing() {
        XCTAssertEqual(PronunciationOverrides.apply([:], to: "Chrome"), "Chrome")
    }

    // MARK: Tal til Apples danske stemmer (AP-92)

    /// Den tekst, stemmen får i appen.
    @MainActor private func apple(_ text: String) -> String { AppleSpeechEngine().spokenText(text) }

    @MainActor func testAppleVoicesGetNumbersFrom21To99AsDigits() {
        for number in 21...99 where number % 10 != 0 {
            XCTAssertEqual(apple("Bogen har \(number) sider."), "Bogen har \(number) sider.")
        }
        XCTAssertEqual(apple("Vi var 26!"), "Vi var 26!")
        XCTAssertEqual(apple("Det koster 257,57 kr. i alt."), "Det koster to hundrede og 57 kroner og 57 i alt.")
        XCTAssertEqual(apple("Hun blev født i 1927."), "Hun blev født i nitten hundrede og 27 .")
        XCTAssertEqual(apple("Toget kører kl. 21.45."), "Toget kører klokken 21 45 .")
        XCTAssertEqual(apple("26 elever kom."), "26 elever kom.")
    }

    /// "37." kan også betyde "syvogtredivte". Et tal, der slutter en sætning, må ikke blive til et ordenstal.
    @MainActor func testNumberBeforeFullStopIsNotAnOrdinal() {
        XCTAssertEqual(apple("Bussen går kl. 8.37."), "Bussen går klokken otte 37 .")
        XCTAssertEqual(apple("Hun er 26. Han er 41."), "Hun er 26 . Han er 41 .")
        XCTAssertEqual(apple("Han sagde: \"Jeg er 57.\""), "Han sagde: \"Jeg er 57 .\"")
        XCTAssertEqual(apple("Der var 20."), "Der var tyve.")
    }

    @MainActor func testAppleVoicesGetOrdinalsTheyCanSay() {
        XCTAssertEqual(apple("Vi rejser den 25. januar."), "Vi rejser den fem og tyvende januar.")
        XCTAssertEqual(apple("Det er hans 31. forsøg."), "Det er hans en og tredivte forsøg.")
        XCTAssertEqual(apple("Det er hendes 53. fødselsdag."), "Det er hendes 53. fødselsdag.")
        XCTAssertEqual(apple("Det er den 60. gang."), "Det er den 60. gang.")
    }

    /// Runde og små tal, og ord der bare ligner, skal stå som før.
    @MainActor func testAppleVoicesKeepOtherWords() {
        XCTAssertEqual(apple("Der er 20 stole og 7 borde."), "Der er tyve stole og syv borde.")
        XCTAssertEqual(apple("Den 3. maj og den 30. juni."), "Den tredje maj og den tredivte juni.")
        XCTAssertEqual(apple("En femogtyveårig og en tier."), "En femogtyveårig og en tier.")
    }

    /// Piper siger de lange ord godt og skal have dem, som før.
    @MainActor func testPiperStillGetsNumbersAsWords() {
        let text = DanishTextNormalizer.normalize("Bogen har 57 sider.")
        XCTAssertEqual(PronunciationOverrides.apply(PiperBackend.danishOverrides, to: text), "Bogen har syvoghalvtreds sider.")
    }

    /// Det gule ord skal stadig ramme det rigtige sted, når stemmen siger "57".
    @MainActor func testHighlightFollowsDigits() {
        let shown = "Det koster 257,57 kr. den 25. maj."
        let spoken = apple(shown)
        let alignment = WordAlignment(original: shown, spoken: spoken)
        func shownWord(at word: String) -> String? {
            let offset = (spoken as NSString).range(of: word).location
            return alignment.originalRange(forSpokenOffset: offset).map { (shown as NSString).substring(with: $0) }
        }
        XCTAssertEqual(shownWord(at: "koster"), "koster")
        XCTAssertEqual(shownWord(at: "maj"), "maj")
        XCTAssertEqual(shownWord(at: "tyvende"), "25")
    }

    func testShippedListsUseLowercaseKeys() {
        XCTAssertFalse(PiperBackend.danishOverrides.isEmpty)
        for list in [PiperBackend.danishOverrides, AppleSpeechEngine.danishOverrides] {
            for (word, spoken) in list {
                XCTAssertEqual(word, word.lowercased(), "nøgler skal være små bogstaver")
                XCTAssertFalse(spoken.isEmpty)
            }
        }
    }
}
