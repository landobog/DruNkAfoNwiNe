import SwiftUI

@main
struct DruNkAfoNwiNeApp: App {
    @StateObject private var viewModel = AppViewModel()
    @StateObject private var updaterController = UpdaterController()

    var body: some Scene {
        WindowGroup("DruNkAfoNwiNe") {
            ContentView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .frame(minWidth: 960, minHeight: 640)
                .onAppear {
                    viewModel.onAppear()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesCommand(updaterController: updaterController)
            }
        }

        Settings {
            SettingsView(viewModel: viewModel, updaterController: updaterController)
                .preferredColorScheme(.dark)
                .frame(width: 600, height: 480)
        }
    }
}
