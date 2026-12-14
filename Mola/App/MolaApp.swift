import SwiftUI

@main
struct MolaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    private static var showsMenuBarItem: Bool {
        #if DEBUG
        return !DebugTools.isHeadless
        #else
        return true
        #endif
    }

    var body: some Scene {
        MenuBarExtra(isInserted: .constant(Self.showsMenuBarItem)) {
            AppRoot { MenuBarView() }
        } label: {
            AppRoot { MenuBarLabel() }
        }
        .menuBarExtraStyle(.window)

        Window("Mola Ayarları", id: SettingsWindow.id) {
            AppRoot { SettingsView() }
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 900, height: 680)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if DebugTools.handleLaunchArguments() { return }
        #endif
        AppState.shared.start()
        #if DEBUG
        DebugTools.runScriptIfRequested()
        Showcase.runIfRequested()
        #endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
