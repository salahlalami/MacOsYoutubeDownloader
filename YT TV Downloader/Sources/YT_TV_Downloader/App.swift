import SwiftUI

@main
struct YT_TV_DownloaderApp: App {
    init() {
        // Disable App Sandbox entitlements are handled in the .entitlements / build settings.
        // Ensure the app appears as a regular NSApplication.
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
