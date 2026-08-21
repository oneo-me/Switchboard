import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        model.terminateAllSessions(forcefully: true)
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct SwitchboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView(model: appDelegate.model)
                .frame(minWidth: 980, minHeight: 740)
        }
        .defaultSize(width: 980, height: 740)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Duplicate Terminal") {
                    appDelegate.model.duplicateActiveTerminal()
                }
                .keyboardShortcut("t", modifiers: .command)

                Divider()

                ForEach(1...9, id: \.self) { position in
                    Button("Select Tab \(position)") {
                        appDelegate.model.activateTab(at: position)
                    }
                    .keyboardShortcut(
                        KeyEquivalent(Character(String(position))),
                        modifiers: .command
                    )
                }
            }
        }

        Settings {
            SettingsView(model: appDelegate.model)
        }
    }
}
