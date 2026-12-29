// Reads and operates the windows of a program from outside, like a person in front of the Mac.
// Only the checks in this folder use it.
//
//   ui read <bundle id>            writes down every text and every button in its windows
//   ui press <bundle id> <button>  presses the last button with that name
//   ui tap <times>                 taps the right Command key
import AppKit
import ApplicationServices

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

/// Every element with words in it, from the top of a window to the bottom.
func elements(of program: String) -> [(element: AXUIElement, role: String, words: String)] {
    guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: program).first else { return [] }
    var found: [(AXUIElement, String, String)] = []
    func walk(_ element: AXUIElement, depth: Int) {
        let role = attribute(element, kAXRoleAttribute) as? String ?? ""
        let words = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute]
            .compactMap { attribute(element, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " / ")
        if !words.isEmpty { found.append((element, role, words)) }
        guard depth < 30 else { return }
        for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { walk(child, depth: depth + 1) }
    }
    let app = AXUIElementCreateApplication(running.processIdentifier)
    for window in attribute(app, kAXWindowsAttribute) as? [AXUIElement] ?? [] { walk(window, depth: 0) }
    return found
}

/// The key goes down and up again. A real keyboard sends the same two events.
func tapRightCommand() {
    let source = CGEventSource(stateID: .hidSystemState)
    for isDown in [true, false] {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: 54, keyDown: isDown) else { exit(1) }
        event.type = .flagsChanged
        event.flags = isDown ? .maskCommand : []
        event.post(tap: .cghidEventTap)
        usleep(15_000)
    }
}

let words = CommandLine.arguments.dropFirst()
switch (words.first, words.count) {
case ("read", 2):
    for item in elements(of: words.last!) { print("\(item.role): \(item.words)") }
case ("press", 3):
    let name = words.last!
    guard let button = elements(of: words[2]).last(where: { $0.role == "AXButton" && $0.words == name }),
          AXUIElementPerformAction(button.element, kAXPressAction as CFString) == .success
    else { print("could not press \(name)"); exit(1) }
case ("tap", 2):
    for _ in 0..<(Int(words.last!) ?? 1) { tapRightCommand(); usleep(30_000) }
default:
    print("usage: ui read <bundle id> | ui press <bundle id> <button> | ui tap <times>"); exit(2)
}
