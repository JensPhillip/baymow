import XCTest
@testable import BaymowKit

/// AP-106: "Tilføj til Baymow" på hjemmesiden. Et link må kun kunne stille et spørgsmål om en stemme, appen selv kender.
final class VoiceLinkTests: XCTestCase {
    private let pack = DownloadableVoice.catalog.first { $0.id == "plapre-4-nano" }!

    private func offer(_ link: String) -> VoiceLink.Offer? { VoiceLink.offer(for: URL(string: link)!) }

    func testTheLinkOnTheWebsiteOffersThePack() throws {
        XCTAssertEqual(offer("baymow://stemme/plapre-4-nano"), .pack(pack))
        XCTAssertEqual(offer("BAYMOW://Stemme/plapre-4-nano/"), .pack(pack))
        // Hvert link på siden skal passe til en stemme i appen, ellers sker der ikke det, der står på knappen.
        let site = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("site/stemmer.html")
        let html = try String(contentsOf: site, encoding: .utf8)
        let links = html.components(separatedBy: "href=\"baymow://").dropFirst().map { "baymow://" + $0.prefix { $0 != "\"" } }
        XCTAssertFalse(links.isEmpty)
        for link in links {
            guard case .pack(let found) = offer(link) else { XCTFail("\(link) findes ikke i appen"); continue }
            XCTAssertTrue(html.contains("\(found.sizeMB) MB"), "størrelsen på siden passer ikke med appen")
        }
    }

    func testALinkCannotBringItsOwnAddressOrDoAnythingElse() {
        XCTAssertEqual(offer("baymow://stemme/plapre-4-nano?url=https://example.com/x&sha256=0"), .pack(pack), "alt andet end navnet er ligegyldigt")
        XCTAssertEqual(offer("baymow://stemme/../../etc"), .unknown)
        XCTAssertEqual(offer("baymow://stemme/en-ny-stemme"), .unknown)
        XCTAssertEqual(offer("baymow://stemme"), .unknown)
        XCTAssertNil(offer("baymow://andet/plapre-4-nano"))
        XCTAssertNil(offer("https://stemme/plapre-4-nano"))
    }

    func testTheCardAsksFirstAndFollowsExamMode() {
        func phase(installed: Bool = false, progress: Double? = nil, error: String? = nil, blocked: [ExamFeature] = []) -> VoiceLink.Phase {
            VoiceLink.phase(of: .pack(pack), isInstalled: installed, progress: progress, error: error, permits: { !blocked.contains($0) })
        }
        XCTAssertEqual(phase(), .ask)
        XCTAssertEqual(phase(progress: 0.4), .downloading(0.4))
        XCTAssertEqual(phase(error: "Fejl"), .failed("Fejl"))
        XCTAssertEqual(phase(progress: 0, error: "Fejl"), .downloading(0), "et nyt forsøg er i gang")
        XCTAssertEqual(phase(installed: true), .ready)
        XCTAssertEqual(phase(blocked: [.voiceDownload]), .blockedByExam)
        XCTAssertEqual(phase(installed: true, blocked: [.aiVoice]), .blockedByExam)
        XCTAssertEqual(VoiceLink.phase(of: .unknown, isInstalled: false, progress: nil, error: nil), .unknown)
    }

    func testTheAppIsRegisteredForTheLink() throws {
        let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Info.plist")
        let info = try XCTUnwrap(try PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: nil) as? [String: Any])
        let types = try XCTUnwrap(info["CFBundleURLTypes"] as? [[String: Any]])
        XCTAssertEqual(types.first?["CFBundleURLSchemes"] as? [String], ["baymow"])
    }
}
