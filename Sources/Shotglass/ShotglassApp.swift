import SwiftUI

@main
struct ShotglassApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        MenuBarExtra("Shotglass", systemImage: "camera.viewfinder") {
            Button("Search Screenshots") {
                openWindow(id: "search")
            }
            .keyboardShortcut("f")

            Button("Open Screenshots Folder") {
                appState.openFolder()
            }

            Button("Re-index Now") {
                appState.scan()
            }

            Divider()

            Button(appState.launchAtLogin ? "Disable Launch at Login" : "Launch at Login") {
                appState.toggleLaunchAtLogin()
            }

            Divider()

            Text(appState.statusText)
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }

        Window("Shotglass", id: "search") {
            SearchWindowView()
                .environmentObject(appState)
                .frame(minWidth: 900, minHeight: 560)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 980, height: 640)
    }
}
