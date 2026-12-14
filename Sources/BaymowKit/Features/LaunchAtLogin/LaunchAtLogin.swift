import ServiceManagement
import SwiftUI

/// Åbn Baymow, når Macen starter (AP-82, brugerens ønske 14. december 2026). Slået fra som standard.
///
/// Sandheden ligger hos macOS (Systemindstillinger → Generelt → Log ind-emner), ikke i Baymows egne
/// indstillinger: brugeren kan også slå det fra dér, og så skal kontakten følge med.

/// Det, Baymow har brug for fra macOS. En protokol, så logikken kan testes uden at røre Macens rigtige liste.
protocol LoginItemService {
    var state: LaunchAtLogin.State { get }
    func register() throws
    func unregister() throws
}

/// macOS' egen liste over programmer, der åbner ved login (`SMAppService`, macOS 13 og nyere).
struct SystemLoginItem: LoginItemService {
    var state: LaunchAtLogin.State {
        switch SMAppService.mainApp.status {
        case .enabled: return .on
        case .requiresApproval: return .needsApproval
        default: return .off
        }
    }

    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
}

@MainActor
final class LaunchAtLogin: ObservableObject {
    enum State: Equatable {
        case off
        case on
        /// Slået til i Baymow, men macOS venter på, at brugeren siger ja i Systemindstillinger.
        case needsApproval
    }

    @Published private(set) var state: State
    /// macOS afviste ændringen (fx fordi Baymow ikke ligger i Programmer).
    @Published private(set) var failed = false

    private let service: LoginItemService

    init(service: LoginItemService = SystemLoginItem()) {
        self.service = service
        state = service.state
    }

    /// Kontakten står til, også mens macOS venter på brugerens ja.
    var isOn: Bool { state != .off }

    func set(_ on: Bool) {
        do {
            if on { try service.register() } else { try service.unregister() }
            failed = false
        } catch {
            failed = true
        }
        state = service.state
        // macOS kan kaste en fejl, selv om ændringen er slået igennem (fx "allerede slået til").
        if isOn == on { failed = false }
    }

    /// Læser igen fra macOS, når Baymow kommer frem: brugeren kan have ændret det i Systemindstillinger.
    func refresh() {
        let current = service.state
        if current != state {
            state = current
            failed = false
        }
    }

    static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}

/// Rækken nederst på siden Start.
struct LaunchAtLoginSection: View {
    @StateObject private var model = LaunchAtLogin()

    var body: some View {
        Section {
            OptionRow(symbol: "power", color: .green, title: "Åbn, når Macen starter",
                      subtitle: "Så er Baymow altid klar.",
                      help: "Baymow åbner af sig selv, når du tænder Macen og logger ind. Den lægger sig stille i menulinjen øverst på skærmen, uden at vise et vindue.",
                      isOn: Binding(get: { model.isOn }, set: { model.set($0) }))
            if model.state == .needsApproval {
                notice("Din Mac skal have dit ja først.", button: "Åbn Systemindstillinger",
                       help: "Åbner Systemindstillinger → Generelt → Log ind-emner. Slå Baymow til dér.")
            } else if model.failed {
                notice("Det kunne ikke ændres her.", button: "Åbn Systemindstillinger",
                       help: "Åbner Systemindstillinger → Generelt → Log ind-emner. Dér kan du selv tilføje eller fjerne Baymow.")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refresh()
        }
    }

    private func notice(_ text: String, button: String, help: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
            Text(text)
            Spacer()
            Button { LaunchAtLogin.openSystemSettings() } label: { Label(button, systemImage: "gear") }
                .help(help)
        }
    }
}
