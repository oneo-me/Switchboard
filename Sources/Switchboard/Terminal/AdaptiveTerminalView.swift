import AppKit
import SwiftTerm

final class AdaptiveTerminalView: LocalProcessTerminalView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applySystemColors()
    }

    func applySystemColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            configureNativeColors()
        }
    }
}
