import AppKit
import SwiftUI

/// Baymows ikon (AP-97 og AP-98, brugerens ønsker 27. december 2026). Den enkle gås er logoet og standard. Man kan også
/// vælge den store gås eller et diskret ikon, som kun viser, hvad programmet gør: tekst, der bliver afspillet.
///
/// Valget gælder menulinjen, Dock (mens Baymow kører) og mærket på Baymows knapper. Programfilen selv har altid den enkle gås:
/// at skifte dens ikon ville ændre den signerede app.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case goose, bigGoose, discreet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .goose: return "Gåsen"
        case .bigGoose: return "Den store gås"
        case .discreet: return "Diskret"
        }
    }

    var detail: String {
        switch self {
        case .goose: return "Baymows logo. Det er standard."
        case .bigGoose: return "Hele gåsen med hoved og hals."
        case .discreet: return "Falder i ét med dine andre programmer."
        }
    }

    /// Pladens farve.
    var plate: Color {
        switch self {
        case .goose: return GooseLogo.navy
        case .bigGoose: return GooseLogo.sky
        case .discreet: return Color(red: 0x5B / 255, green: 0x64 / 255, blue: 0x72 / 255)
        }
    }

    /// Tegningens plads på pladen, som er 100 × 100.
    private var place: CGAffineTransform {
        switch self {
        case .goose: return CGAffineTransform(a: 0.8, b: 0, c: 0, d: 0.8, tx: 10, ty: 10)
        case .bigGoose: return CGAffineTransform(a: 0.88, b: 0, c: 0, d: 0.88, tx: 6, ty: 12)   // halsen står på kanten
        case .discreet: return CGAffineTransform(a: 0.64, b: 0, c: 0, d: 0.64, tx: 18, ty: 18)
        }
    }

    /// Tegningens dele, som de ligger på pladen, med y nedad.
    var partsOnPlate: [(path: Path, color: Color)] { parts.map { ($0.path.applying(place), $0.color) } }

    /// Tegningens dele på deres eget felt på 100 × 100 med y nedad.
    private var parts: [(path: Path, color: Color)] {
        switch self {
        case .goose: return [(GooseLogo.eyes, .white), (GooseLogo.beak, GooseLogo.beakColor)]
        case .bigGoose:
            return [(GooseLogo.head, GooseLogo.navy), (GooseLogo.headEyes, .white), (GooseLogo.headBeak, GooseLogo.beakColor)]
        case .discreet: return [(Self.textLines, Color(red: 0xDD / 255, green: 0xE2 / 255, blue: 0xE9 / 255)), (Self.play, .white)]
        }
    }

    /// Fire linjer tekst. De to nederste er korte og gør plads til afspil-knappen.
    private static let textLines = Path { path in
        for line in [(18.0, 72.0), (38, 72), (58, 32), (78, 32)] {
            path.addRoundedRect(in: CGRect(x: 14, y: line.0, width: line.1, height: 10.5), cornerSize: CGSize(width: 2.5, height: 2.5))
        }
    }

    /// Afspil: en trekant med bløde hjørner.
    private static let play: Path = {
        let corners = Path { path in
            path.addLines([CGPoint(x: 59, y: 59), CGPoint(x: 84, y: 74), CGPoint(x: 59, y: 89)])
            path.closeSubpath()
        }
        return corners.union(corners.strokedPath(StrokeStyle(lineWidth: 6, lineJoin: .round)))
    }()

    // MARK: Billeder til macOS

    /// Ikonet i menulinjen. Ét billede i én farve, som macOS selv gør sort eller hvidt.
    var menuBarImage: NSImage {
        let side: CGFloat = 18
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(NSColor.black.cgColor)
            for path in menuBarPaths {
                context.addPath(path.cgPath)
                context.fillPath()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Baymow"
        return image
    }

    /// Tegningen på 18 × 18. Den store gås kan ikke ses så småt, så den bruger den enkle. Det diskrete ikon har sin egen, hvor
    /// linjerne følger skærmens punkter, så de står skarpt.
    private var menuBarPaths: [Path] {
        switch self {
        case .goose, .bigGoose:
            return [GooseLogo.eyes, GooseLogo.beak].map { $0.applying(CGAffineTransform(scaleX: 0.18, y: 0.18)) }
        case .discreet:
            let lines = Path { path in
                for line in [(2.0, 14.0), (6, 14), (10, 6), (14, 6)] {
                    path.addRoundedRect(in: CGRect(x: 2, y: line.0, width: line.1, height: 2), cornerSize: CGSize(width: 0.5, height: 0.5))
                }
            }
            let corners = Path { path in
                path.addLines([CGPoint(x: 10.5, y: 10), CGPoint(x: 15.5, y: 13), CGPoint(x: 10.5, y: 16)])
                path.closeSubpath()
            }
            return [lines, corners.union(corners.strokedPath(StrokeStyle(lineWidth: 1, lineJoin: .round)))]
        }
    }

    /// Ikonet i Dock, mens Baymow kører. Nil: brug programmets eget ikon, som er gåsen.
    var dockImage: NSImage? { self == .goose ? nil : appImage(side: 512) }

    /// Ikonet i Apples mål: pladen fylder 824 af 1024.
    func appImage(side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: side / 1024, y: side / 1024)
            let area = CGRect(x: 100, y: 100, width: 824, height: 824)
            context.addPath(Path(roundedRect: area, cornerRadius: 185, style: .continuous).cgPath)
            context.setFillColor(NSColor(plate).cgColor)
            context.fillPath()
            context.addPath(Path(roundedRect: area, cornerRadius: 185, style: .continuous).cgPath)
            context.clip()
            context.translateBy(x: area.minX, y: area.minY)
            context.scaleBy(x: 8.24, y: 8.24)
            for part in partsOnPlate {
                context.addPath(part.path.cgPath)
                context.setFillColor(NSColor(part.color).cgColor)
                context.fillPath()
            }
            return true
        }
    }
}

/// Brugerens valg af ikon. Brugeren vælger altid selv (velkomsten eller Indstillinger). Indtil da vises gåsen.
@MainActor
final class AppIconSettings: ObservableObject {
    static let key = "appIcon"
    /// Fælles for menulinjen, Dock og alle steder, mærket vises.
    static var shared = AppIconSettings()

    @Published private(set) var choice: AppIconChoice
    /// Har brugeren valgt? Så er trinnet i velkomsten klaret.
    @Published private(set) var hasChosen: Bool

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let chosen = defaults.string(forKey: Self.key).flatMap(AppIconChoice.init(rawValue:))
        choice = chosen ?? .goose
        hasChosen = chosen != nil
    }

    func choose(_ new: AppIconChoice) {
        defaults.set(new.rawValue, forKey: Self.key)
        if choice != new { choice = new }
        hasChosen = true
    }
}

// MARK: - Visning

/// Baymows mærke: på knapperne, i velkomsten og i vejledningen. Følger brugerens valg af ikon.
struct BaymowMark: View {
    var size: CGFloat = 40
    /// Vis netop dette ikon i stedet for det valgte (i listen, hvor man vælger).
    var fixed: AppIconChoice?

    @ObservedObject private var icon = AppIconSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    init(size: CGFloat = 40, fixed: AppIconChoice? = nil) {
        self.size = size
        self.fixed = fixed
    }

    var body: some View {
        let choice = fixed ?? icon.choice
        let plate = RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
        ZStack {
            choice.plate
            ForEach(Array(choice.partsOnPlate.enumerated()), id: \.offset) { _, part in
                part.path.applying(CGAffineTransform(scaleX: size / 100, y: size / 100)).fill(part.color)
            }
        }
        .frame(width: size, height: size)
        .clipShape(plate)
        // Den mørke plade skal kunne ses på en mørk baggrund.
        .overlay { if colorScheme == .dark { plate.strokeBorder(.white.opacity(0.2), lineWidth: max(0.5, size / 60)) } }
        .shadow(color: .black.opacity(0.14), radius: 2, y: 1)
        .accessibilityElement()
        .accessibilityLabel("Baymow")
    }
}

/// De tre kort i velkomsten. Intet er valgt på forhånd.
struct AppIconCards: View {
    @ObservedObject var icon: AppIconSettings
    let choose: (AppIconChoice) -> Void

    var body: some View {
        HStack(spacing: 14) {
            ForEach(AppIconChoice.allCases) { option in
                Button { choose(option) } label: { card(option) }.buttonStyle(.plain)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func card(_ option: AppIconChoice) -> some View {
        let selected = icon.hasChosen && icon.choice == option
        return VStack(spacing: 10) {
            BaymowMark(size: 64, fixed: option)
            Text(option.title).font(.headline)
            Text(option.detail).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title2).foregroundStyle(selected ? Color.accentColor : .secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.primary.opacity(selected ? 0.08 : 0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Fanen Ikon under Indstillinger.
struct AppIconPage: View {
    @ObservedObject private var icon = AppIconSettings.shared

    var body: some View {
        Section {
            ForEach(AppIconChoice.allCases) { option in
                Button { icon.choose(option) } label: { row(option) }.buttonStyle(.plain)
            }
        } footer: {
            Label("Øverst på skærmen er de to gæs ens. Når Baymow er lukket, og i Finder, ser du altid den enkle.", systemImage: "info.circle")
                .font(.callout).foregroundStyle(.secondary)
        }
    }

    private func row(_ option: AppIconChoice) -> some View {
        let selected = icon.choice == option
        return HStack(spacing: 14) {
            BaymowMark(size: 40, fixed: option)
            VStack(alignment: .leading, spacing: 2) {
                Text(option.title).font(.headline)
                Text(option.detail).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title2).foregroundStyle(selected ? Color.accentColor : .secondary)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .help("Ikonet vises i menulinjen øverst, i Dock og på Baymows knapper.")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
