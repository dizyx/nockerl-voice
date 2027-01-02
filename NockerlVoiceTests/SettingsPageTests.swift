import AppKit
import NockerlDesign
import SwiftUI
import XCTest

/// The window has one size, and both tabs of the settings fit into it. Nobody has to scroll there.
@MainActor
final class SettingsPageTests: XCTestCase {
    /// The size of the window in `DashboardView`, without its sidebar.
    private let room = NSSize(width: 880 - NockerlSize.containerXs, height: 600)

    func testBothTabsFitIntoTheWindow() throws {
        for tab in AppSettingsSection.Tab.allCases {
            let page = NSHostingView(rootView: AppSettingsSection(tab: tab))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: room), styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = page
            defer { window.close() }
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            page.layoutSubtreeIfNeeded()

            let content = try XCTUnwrap(scrollView(in: page)?.documentView)
            XCTAssertLessThanOrEqual(content.frame.height, room.height, "the tab \(tab) has to scroll")
        }
    }

    /// The one of the whole page. The row of tabs has one of its own inside.
    private func scrollView(in view: NSView) -> NSScrollView? {
        view as? NSScrollView ?? view.subviews.lazy.compactMap(scrollView).first
    }
}
