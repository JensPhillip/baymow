import SwiftUI

/// Siden "Eksamen" under Indstillinger (AP-80): slå eksamenstilstand til, og tillad enkelte funktioner.
struct ExamModeSettingsPage: View {
    @ObservedObject var exam: ExamModeSettings
    /// Undtagelser for det, der er slået til (AP-98).
    var offers: (ExamFeature) -> Bool = { _ in true }
    @State private var confirmOff = false

    /// En undtagelse, der allerede er tilladt, vises altid – ellers var der et skjult hul i spærren.
    static func visibleExceptions(allowed: Set<ExamFeature>, offers: (ExamFeature) -> Bool) -> [ExamFeature] {
        ExamFeature.allCases.filter { allowed.contains($0) || offers($0) }
    }

    var body: some View {
        Section {
            OptionRow(symbol: "graduationcap.fill", color: .red, title: "Eksamenstilstand",
                      subtitle: exam.isOn ? "Slået til: ingen AI og intet internet." : "Spærrer al AI og alt internet i Baymow.",
                      help: "Når eksamenstilstand er slået til, bruger Baymow hverken AI eller internet. Oplæsning med Macens egne stemmer, tekst fra skærmen, skrivehjælp og Macens almindelige stavekontrol virker stadig. Du kan tillade enkelte funktioner nedenfor.",
                      isOn: Binding(get: { exam.isOn }, set: { on in
                          if on { exam.isOn = true } else { confirmOff = true }
                      }))
            Label("Spørg din skole, hvad du må bruge til prøven.", systemImage: "questionmark.bubble")
        }
        .alert("Slå eksamenstilstand fra?", isPresented: $confirmOff) {
            Button("Slå fra", role: .destructive) { exam.isOn = false }
            Button("Behold", role: .cancel) {}
        } message: {
            Text("Så kan Baymow bruge AI og internet igen. Er du til eksamen, så lad den være slået til.")
        }

        Section {
            ForEach(Self.visibleExceptions(allowed: exam.allowed, offers: offers)) { feature in
                Toggle(isOn: Binding(get: { exam.allowed.contains(feature) }, set: { on in
                    if on { exam.allowed.insert(feature) } else { exam.allowed.remove(feature) }
                })) {
                    HStack(spacing: 10) {
                        IconTile(symbol: feature.symbol, color: exam.permits(feature) ? .green : .red, size: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(feature.title)
                            Text(feature.detail).font(.callout).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .help("Slå til for at tillade \(feature.title.lowercased()) under eksamen.")
            }
        } header: {
            Label("Tillad under eksamen", systemImage: "checkmark.shield")
        } footer: {
            Text("Alt er spærret, indtil du selv tillader det.").foregroundStyle(.secondary)
        }

        Section {
            ForEach(["Oplæsning med Macens stemmer", "Tekst fra skærmen", "Skrivehjælp", "Macens almindelige stavekontrol"], id: \.self) { name in
                Label(name, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            }
        } header: {
            Label("Bruger hverken AI eller internet", systemImage: "speaker.wave.2")
        }
    }
}

/// Felt øverst på Start, når eksamenstilstand er slået til.
struct ExamModeBanner: View {
    @ObservedObject var exam: ExamModeSettings
    let open: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: "graduationcap.fill", color: .red, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("Eksamenstilstand er slået til").font(.headline)
                Text(exam.allowed.isEmpty ? "Ingen AI og intet internet."
                     : "Ingen AI og intet internet, undtagen: " + ExamFeature.allCases.filter { exam.allowed.contains($0) }
                        .map { $0.title.lowercased() }.joined(separator: ", ") + ".")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button { open() } label: { Label("Eksamen", systemImage: "arrow.right") }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
