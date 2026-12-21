import Combine
import Foundation
import Sparkle
import SwiftUI

/// Wraps Sparkle 2's `SPUStandardUpdaterController` for SwiftUI menu bar and settings actions.
@MainActor
final class UpdaterController: ObservableObject {
    let updater: SPUUpdater
    private let controller: SPUStandardUpdaterController

    @Published var canCheckForUpdates = false

    init() {
        self.controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        self.updater = controller.updater
        // Start only when Info.plist contains a real feed URL to prevent alert noise in dev builds.
        if let feedURL = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
           !feedURL.contains("example.org") {
            controller.startUpdater()
        }
        updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}

struct CheckForUpdatesCommand: View {
    @ObservedObject var updaterController: UpdaterController

    var body: some View {
        Button("Check for Updates…") {
            updaterController.checkForUpdates()
        }
        .disabled(!updaterController.canCheckForUpdates)
    }
}
