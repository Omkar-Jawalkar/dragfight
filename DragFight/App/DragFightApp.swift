import SwiftUI

@main
struct DragFightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var settings = SettingsStore.shared
    @StateObject private var appModel = AppViewModel.shared

    var body: some Scene {
        MenuBarExtra("DragFight", systemImage: "figure.fencing") {
            MenuBarView()
                .environmentObject(settings)
                .environmentObject(appModel)
        }
        .menuBarExtraStyle(.menu)
    }
}
