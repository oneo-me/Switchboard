import AppKit
import SwiftTerm

final class AdaptiveTerminalView: LocalProcessTerminalView {
    static let defaultCursorStyle = CursorStyle.steadyBar

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applySystemColors()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applySystemColors()
    }

    override func cursorStyleChanged(source: Terminal, newStyle: CursorStyle) {
        super.cursorStyleChanged(
            source: source,
            newStyle: newStyle == .blinkBlock ? Self.defaultCursorStyle : newStyle
        )
    }

    func applySystemColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            configureNativeColors()
        }
    }
}
