import SwiftUI

@main
struct MjigApp: App {
    @StateObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra {
            SettingsView()
                .environmentObject(state)
                .frame(width: 280)
        } label: {
            Image(systemName: state.isJiggling ? "computermouse.fill" : "computermouse")
        }
        .menuBarExtraStyle(.window)
    }
}
