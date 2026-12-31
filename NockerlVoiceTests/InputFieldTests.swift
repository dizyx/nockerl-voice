import AppKit
import NockerlDesign
import SwiftUI
import XCTest
// Code under test (NockerlVoice/UI/InputField.swift) is compiled directly into this non-hosted
// test bundle, so no module import is needed.

/// InputField paints the gray words of an empty field itself, because those of macOS can't be read.
/// So it also has to do the rest that macOS does for its own words: get out of the way of whatever
/// is typed, and tell VoiceOver what the field is called.
///
/// All of this looks at a real field, in a window that is never on the screen.
@MainActor
final class InputFieldTests: XCTestCase {

    private final class Typed: ObservableObject {
        @Published var text = ""
    }

    private struct Page: View {
        @ObservedObject var typed: Typed
        let isSecret: Bool

        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            InputField("Gray words", text: $typed.text, isSecret: isSecret)
                .font(.system(size: 40))
                .frame(width: 300, height: 60)
                .background(NockerlPalette.resolve(colorScheme).canvasAlt)
        }
    }

    private let typed = Typed()
    private var window: NSWindow!
    private var page: NSView!

    override func tearDown() async throws {
        window?.close()
        window = nil
        page = nil
    }

    // MARK: - The words

    /// This only watches our color. The words of macOS (1.8 in light, 2.2 in dark) would pass here,
    /// because a picture that was never on a screen shows them too dark. The test for VoiceOver
    /// finds those.
    func testTheWordsAreDarkOrLightEnoughToRead() throws {
        for scheme in [ColorScheme.light, .dark] {
            open(in: scheme)
            XCTAssertGreaterThanOrEqual(try contrastOfTheWords(), 4.5, "\(scheme)")
        }
    }

    func testTheWordsGoWhenSomethingIsTypedAndComeBackWhenItIsGone() throws {
        open()
        XCTAssertTrue(try areTheWordsThere())

        try editor().insertText("a", replacementRange: .none)
        XCTAssertFalse(try areTheWordsThere(), "something is typed")

        try editor().deleteBackward(nil)
        XCTAssertTrue(try areTheWordsThere(), "it is deleted")

        try editor().insertText("a", replacementRange: .none)
        settle()
        typed.text = ""   // as after "Add word": the app empties the field, and the cursor stays
        XCTAssertTrue(try areTheWordsThere(), "the app has emptied the field")
    }

    /// An accent that waits for its letter is on the screen, but the app does not have it yet.
    func testTheWordsGoWhileALetterIsComposed() throws {
        open()
        try compose("´")
        XCTAssertEqual(typed.text, "", "the app doesn't know about it, or this test shows nothing")
        XCTAssertFalse(try areTheWordsThere(), "it is being composed")

        try editor().insertText("é", replacementRange: .none)
        XCTAssertFalse(try areTheWordsThere(), "it is finished")
        XCTAssertEqual(typed.text, "é")
    }

    /// macOS has two ways to say so.
    func testTheWordsComeBackWhenSomebodyGivesUpComposing() throws {
        open()
        try compose("´")
        try compose("")
        XCTAssertTrue(try areTheWordsThere(), "nothing is being composed any more")

        try compose("´")
        try editor().insertText("", replacementRange: .none)
        XCTAssertTrue(try areTheWordsThere(), "nothing takes its place")
    }

    func testTheWordsStayWhenALetterIsComposedInAnotherField() throws {
        open()
        let other = NSTextView()
        other.setMarkedText("´", selectedRange: NSRange(location: 1, length: 0), replacementRange: .none)
        XCTAssertTrue(other.hasMarkedText())
        NotificationCenter.default.post(name: NSText.didChangeNotification, object: other)
        XCTAssertTrue(try areTheWordsThere())
    }

    // MARK: - VoiceOver

    func testVoiceOverKnowsWhatTheFieldIsCalled() throws {
        // VoiceOver announces itself like this. Before that, SwiftUI has nothing to tell.
        NSApplication.shared.perform(NSSelectorFromString("accessibilitySetValue:forAttribute:"), with: true, with: "AXEnhancedUserInterface")
        for isSecret in [false, true] {
            open(isSecret: isSecret)
            let found = try XCTUnwrap(page.accessibilityChildren()?.first as? any NSAccessibilityProtocol)
            XCTAssertEqual(found.accessibilityLabel(), "Gray words")
            XCTAssertEqual(found.accessibilityPlaceholderValue() ?? "", "", "macOS would paint its own words over ours")
        }
    }

    // MARK: - In front of the field

    private func open(in scheme: ColorScheme = .light, isSecret: Bool = false) {
        window?.close()
        page = NSHostingView(rootView: Page(typed: typed, isSecret: isSecret).environment(\.colorScheme, scheme))
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 60), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = page
        settle()
    }

    private func field() throws -> NSTextField {
        func search(_ view: NSView) -> NSTextField? {
            view as? NSTextField ?? view.subviews.lazy.compactMap(search).first
        }
        return try XCTUnwrap(search(page))
    }

    /// Where the cursor blinks. macOS has one of these for a whole window.
    private func editor() throws -> NSTextView {
        if window.firstResponder is NSWindow {
            window.makeFirstResponder(try field())
            settle()
        }
        return try XCTUnwrap(window.firstResponder as? NSTextView)
    }

    private func compose(_ letters: String) throws {
        try editor().setMarkedText(letters, selectedRange: NSRange(location: (letters as NSString).length, length: 0), replacementRange: .none)
        settle()
    }

    private func settle() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
    }

    // MARK: - Its picture

    /// The words reach far to the right, and what these tests type does not.
    private func areTheWordsThere() throws -> Bool {
        let picture = try picture()
        let ground = try luminance(picture, 0, 0)
        return try (picture.pixelsWide / 3 ..< picture.pixelsWide).contains { x in
            try (0 ..< picture.pixelsHigh).contains { y in try contrast(ground, luminance(picture, x, y)) > 1.2 }
        }
    }

    private func contrastOfTheWords() throws -> Double {
        let picture = try picture()
        let ground = try luminance(picture, 0, 0)
        return try (0 ..< picture.pixelsWide).map { x in
            try (0 ..< picture.pixelsHigh).map { y in try contrast(ground, luminance(picture, x, y)) }.max() ?? 1
        }.max() ?? 1
    }

    private func picture() throws -> NSBitmapImageRep {
        settle()
        let picture = try XCTUnwrap(page.bitmapImageRepForCachingDisplay(in: page.bounds))
        page.cacheDisplay(in: page.bounds, to: picture)
        return picture
    }

    /// With the numbers as they are. They are those of our palette, and only labelled with the
    /// color profile of the screen, so converting them would make them wrong.
    private func luminance(_ picture: NSBitmapImageRep, _ x: Int, _ y: Int) throws -> Double {
        let color = try XCTUnwrap(picture.colorAt(x: x, y: y))
        func linear(_ part: CGFloat) -> Double { part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    }

    private func contrast(_ a: Double, _ b: Double) -> Double {
        (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

private extension NSRange {
    /// Where the cursor is.
    static let none = NSRange(location: NSNotFound, length: 0)
}
