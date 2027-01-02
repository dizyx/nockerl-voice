import NockerlDesign
import SwiftUI

/// App-wide settings: reached via the cog pinned at the bottom of the sidebar.
/// Holds preferences that affect the whole app (appearance, startup), as opposed
/// to the per-feature Transcription / Vocabulary panes.
struct AppSettingsSection: View {
    @ObservedObject private var settings = SettingsStore.shared
    @StateObject private var micMonitor = MicMonitor()
    @State private var launchAtLogin = SettingsStore.shared.launchAtLogin
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = NockerlPalette.resolve(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: NockerlSpace.space4) {
                SectionTitle(.settings)

                // The setting groups live inside the recessed container well: the same
                // `.nockerlWell(.container)` grammar as Styles/Vocabulary.
                //
                // The well HUGS its content (no `maxHeight: .infinity`), and the page scrolls.
                VStack(alignment: .leading, spacing: NockerlSpace.space3) {
                    NockerlFormSection("Appearance") {
                        // Same options/order/labels; onSelect performs the exact same
                        // settings.appearance write the Binding did: didSet persists
                        // immediately, and propagation stays reactive (DashboardView's
                        // .preferredColorScheme reads this @Published value).
                        NockerlSegmented(
                            options: AppAppearance.allCases,
                            selected: settings.appearance,
                            label: { $0.label },
                            onSelect: { settings.appearance = $0 }
                        )
                    }

                    // The grounds have a frame of their own, so they stand in the well beside the
                    // cards and not in one. They are 568 points wide there, and from 560 on all
                    // eight stand side by side. Narrower, they are a stack higher than the window.
                    VStack(alignment: .leading, spacing: NockerlSpace.space2) {
                        Text("BACKGROUND").nockerlType(.eyebrow).foregroundStyle(palette.onCardMuted)
                        NockerlGroundChoice(selection: $settings.ground)
                    }

                    NockerlFormSection("Microphone") {
                        // The framework NockerlSelect: the same
                        // dropdown the Cloud pickers use; one language across the app.
                        NockerlSelect(
                            options: micOptions,
                            selection: $settings.selectedMicUID,
                            placeholder: "System Default"
                        )
                    }

                    NockerlFormSection("Startup") {
                        HStack(spacing: 6) {
                            Text("Launch at login").nockerlType(.bodyMedium).foregroundStyle(palette.onCard)
                            NockerlInfoTip(text: "Start Nockerl Voice automatically when you log in, so the dictation hotkey is always ready.")
                            Spacer()
                            // Keep this chain as it is: local mirror → settings.launchAtLogin
                            // write (SMAppService register/unregister, silent catch) →
                            // read-back, so a failed grant snaps the switch back.
                            NockerlToggle(isOn: $launchAtLogin, accessibilityLabel: "Launch at login")
                                .onChange(of: launchAtLogin) { _, newValue in
                                    settings.launchAtLogin = newValue
                                    launchAtLogin = settings.launchAtLogin
                                }
                        }
                    }

                    NockerlFormSection("Updates") {
                        HStack(spacing: 6) {
                            Text("Check for updates automatically").nockerlType(.bodyMedium).foregroundStyle(palette.onCard)
                            NockerlInfoTip(text: "Look for a new version in the background. This contacts the Nockerl update feed and sends nothing about you or your dictation.")
                            Spacer()
                            // Bound straight to the @Published preference, unlike Launch at
                            // login: there the truth lives in SMAppService and needs a local
                            // mirror to snap back on a failed grant. Here SettingsStore IS the
                            // truth, and its didSet both persists and forwards to Sparkle.
                            NockerlToggle(
                                isOn: $settings.checkForUpdatesAutomatically,
                                accessibilityLabel: "Check for updates automatically"
                            )
                        }
                    }
                }
                .padding(NockerlSpace.space3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nockerlWell(.container)

                // The last thing on the page. Muted and small: it is a reference you go looking
                // for, never something competing with the settings.
                Text(AppVersion.display)
                    .nockerlType(.bodySmall)
                    .foregroundStyle(palette.onCanvasMuted)
                    .textSelection(.enabled)   // so a version can be copied into a bug report
                    .accessibilityLabel("Version \(AppVersion.display)")
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(NockerlSpace.space6)
            // 640 has no size token: kept literal (same as views 03/04), listed.
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var micOptions: [NockerlSelectOption] {
        [NockerlSelectOption(value: "", label: "System Default")]
            + micMonitor.devices.map { NockerlSelectOption(value: $0.uid, label: $0.name) }
    }
}
