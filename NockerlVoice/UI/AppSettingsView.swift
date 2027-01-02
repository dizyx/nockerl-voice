import NockerlDesign
import SwiftUI

/// App-wide settings: reached via the cog pinned at the bottom of the sidebar.
/// Holds preferences that affect the whole app (startup, appearance), as opposed
/// to the per-feature Transcription / Vocabulary panes.
///
/// Two tabs, so that everything fits into the window and nobody has to scroll.
/// `SettingsPageTests` checks that for both.
struct AppSettingsSection: View {
    enum Tab: String, CaseIterable {
        case general, appearance
    }

    @ObservedObject private var settings = SettingsStore.shared
    @State private var tab: String
    @Environment(\.colorScheme) private var colorScheme

    init(tab: Tab = .general) {
        _tab = State(initialValue: tab.rawValue)
    }

    var body: some View {
        let palette = NockerlPalette.resolve(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: NockerlSpace.space4) {
                SectionTitle(.settings)
                NockerlTabs(
                    tabs: [
                        NockerlTabItem(
                            value: Tab.general.rawValue, label: "General",
                            icon: AnyView(Image(systemName: "slider.horizontal.3"))
                        ),
                        NockerlTabItem(
                            value: Tab.appearance.rawValue, label: "Appearance",
                            icon: AnyView(Image(systemName: "paintpalette"))
                        ),
                    ],
                    selection: $tab,
                    label: "Settings",
                    variant: .underline
                ) { value in
                    if value == Tab.appearance.rawValue {
                        AppearanceTab(settings: settings)
                    } else {
                        GeneralTab(settings: settings)
                    }
                }
            }
            .padding(NockerlSpace.space6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // No elastic bounce when the content already fits, as on the Transcription page. The
        // ScrollView stays all the same: without it, anything that ever does overflow would be
        // cut off.
        .scrollBounceBehavior(.basedOnSize)
        // Pinned to the PANE's corner via an overlay rather than appended to the stack, so
        // it stays in one place whichever tab is open. Muted and small: it is a reference you
        // go looking for, never something competing with the settings.
        .overlay(alignment: .bottomTrailing) {
            Text(AppVersion.display)
                .nockerlType(.bodySmall)
                .foregroundStyle(palette.onCanvasMuted)
                .textSelection(.enabled)   // so a version can be copied into a bug report
                .padding(NockerlSpace.space6)
                .accessibilityLabel("Version \(AppVersion.display)")
        }
    }
}

/// What the app does: which microphone it takes, and what it does by itself.
private struct GeneralTab: View {
    @ObservedObject var settings: SettingsStore
    @StateObject private var micMonitor = MicMonitor()
    @State private var launchAtLogin = SettingsStore.shared.launchAtLogin
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = NockerlPalette.resolve(colorScheme)
        VStack(alignment: .leading, spacing: NockerlSpace.space4) {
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
    }

    private var micOptions: [NockerlSelectOption] {
        [NockerlSelectOption(value: "", label: "System Default")]
            + micMonitor.devices.map { NockerlSelectOption(value: $0.uid, label: $0.name) }
    }
}

/// How the app looks: light or dark, and what moves behind the window.
private struct AppearanceTab: View {
    @ObservedObject var settings: SettingsStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = NockerlPalette.resolve(colorScheme)
        VStack(alignment: .leading, spacing: NockerlSpace.space4) {
            NockerlFormSection("Theme") {
                // `onSelect` writes the setting, and its didSet persists at once. The rest is
                // reactive: DashboardView's .preferredColorScheme reads this @Published value.
                NockerlSegmented(
                    options: AppAppearance.allCases,
                    selected: settings.appearance,
                    label: { $0.label },
                    onSelect: { settings.appearance = $0 }
                )
            }

            // The grounds have a frame of their own, so they stand below the card and not in one.
            // From 560 points on all eight stand side by side, and here they have 576. In a card,
            // or on a narrower page, they would be a stack that is higher than the window.
            VStack(alignment: .leading, spacing: NockerlSpace.space2) {
                Text("BACKGROUND").nockerlType(.eyebrow).foregroundStyle(palette.onCardMuted)
                NockerlGroundChoice(selection: $settings.ground)
            }
        }
    }
}
