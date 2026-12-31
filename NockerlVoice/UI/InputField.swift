import AppKit
import NockerlDesign
import SwiftUI

/// One line to type in. Take this one everywhere, never `TextField` or `SecureField`.
///
/// macOS paints the gray words of an empty field in a quarter of black or white, and no color
/// given to them changes that. On our grounds it is a contrast of about 2, and words need 4.5.
/// So the words here are our own. They stand behind the field, where macOS had them.
struct InputField: View {
    private let prompt: String
    @Binding private var text: String
    private let isSecret: Bool

    @FocusState private var hasCursor: Bool
    @State private var isComposing = false
    @Environment(\.colorScheme) private var colorScheme

    /// - Parameters:
    ///   - prompt: The gray words while the field is empty. VoiceOver calls the field by them, too,
    ///     unless it gets an `accessibilityLabel` of its own.
    ///   - isSecret: For a key or a password. The field shows dots.
    init(_ prompt: String, text: Binding<String>, isSecret: Bool = false) {
        self.prompt = prompt
        self._text = text
        self.isSecret = isSecret
    }

    var body: some View {
        field
            .textFieldStyle(.plain)
            .focused($hasCursor)
            .accessibilityLabel(prompt)
            .background(alignment: .leading) {
                if text.isEmpty && !isComposing {
                    Text(prompt)
                        .foregroundColor(NockerlPalette.resolve(colorScheme).onCardMuted)
                        .lineLimit(1)
                        .accessibilityHidden(true)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSText.didChangeNotification)) { change in
                // An accent that waits for its letter, or Japanese that is not finished, is on the
                // screen already and not in `text` yet. The third question is there because this
                // comes a moment too early when somebody gives up composing: the field is empty
                // then, and still says that something is being composed.
                let editor = change.object as? NSTextView
                isComposing = hasCursor && editor?.hasMarkedText() == true && editor?.string.isEmpty == false
            }
    }

    /// Without words, so that macOS paints none.
    @ViewBuilder
    private var field: some View {
        if isSecret {
            SecureField("", text: $text)
        } else {
            TextField("", text: $text)
        }
    }
}
