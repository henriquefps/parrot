import AppKit
import CoreGraphics
import Foundation

/// Injects text at the current cursor location.
///
/// Default mode is clipboard + synthesized ⌘V: the whole string lands in one
/// atomic paste, which most apps (including terminal UIs that redraw the
/// input line on every keystroke) treat as bracketed paste rather than N
/// individual keystrokes. The older approach — synthesizing keyboard events
/// with `CGEventKeyboardSetUnicodeString` in 20-char chunks with no pacing —
/// is kept as a fallback for fields that reject synthetic paste (some secure
/// password fields); it's also what caused duplicated/garbled text on longer
/// dictations when the target app's redraw couldn't keep up with the
/// keystroke burst.
enum TextInjector {
    enum Mode { case paste, typeUnicode }

    static func inject(_ text: String, mode: Mode = .paste) {
        guard !text.isEmpty else { return }
        switch mode {
        case .paste: injectViaPaste(text)
        case .typeUnicode: injectViaTyping(text)
        }
    }

    /// Copies to the general pasteboard, synthesizes ⌘V, then restores
    /// whatever was there before — dictating shouldn't clobber the user's
    /// copy buffer.
    private static func injectViaPaste(_ text: String) {
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        let ourChangeCount = pasteboard.changeCount

        postCmdV()

        // Give the target app a moment to read the pasteboard before
        // restoring it — otherwise a slow app can end up pasting the
        // restored (old) contents instead of the dictated text.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            guard pasteboard.changeCount == ourChangeCount else { return }
            pasteboard.clearContents()
            if let previous { pasteboard.setString(previous, forType: .string) }
        }
    }

    private static func postCmdV() {
        let vKeycode: CGKeyCode = 9  // kVK_ANSI_V

        let down = CGEvent(keyboardEventSource: nil, virtualKey: vKeycode, keyDown: true)
        down?.flags = .maskCommand
        down?.post(tap: .cgSessionEventTap)

        let up = CGEvent(keyboardEventSource: nil, virtualKey: vKeycode, keyDown: false)
        up?.flags = .maskCommand
        up?.post(tap: .cgSessionEventTap)
    }

    /// Splits long strings into chunks because the underlying API has a
    /// per-event character limit (~20 chars).
    private static func injectViaTyping(_ text: String) {
        let utf16 = Array(text.utf16)
        let chunkSize = 20
        var index = 0

        while index < utf16.count {
            let end = min(index + chunkSize, utf16.count)
            var chunk = Array(utf16[index..<end])
            postChunk(&chunk)
            index = end
        }
    }

    private static func postChunk(_ chunk: inout [UniChar]) {
        let length = chunk.count
        guard length > 0 else { return }

        let down = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)
        down?.keyboardSetUnicodeString(stringLength: length, unicodeString: &chunk)
        down?.post(tap: .cgSessionEventTap)

        let up = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)
        up?.keyboardSetUnicodeString(stringLength: length, unicodeString: &chunk)
        up?.post(tap: .cgSessionEventTap)
    }
}
