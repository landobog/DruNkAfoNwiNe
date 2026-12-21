import SwiftUI

struct SteamView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Windows Steam Engine")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
                Text("Watches steamapps/*.acf in real time and launches titles directly via -applaunch.")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.6))
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(viewModel.isSteamInstalled ? "Steam Installed" : "Steam Not Installed")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Managed prefix: ~/Library/Application Support/DruNkAfoNwiNe/Prefixes/steam")
                        .font(.caption.monospaced())
                        .foregroundStyle(.white.opacity(0.55))
                    Text("Flags: -no-sandbox -cef-disable-gpu")
                        .font(.caption.monospaced())
                        .foregroundStyle(Theme.accentCyan)
                }
                Spacer()

                if viewModel.isSteamInstalled {
                    Button("Open Steam Client") {
                        viewModel.launchSteamClient(silent: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accentCyan)
                } else {
                    Button(viewModel.isInstallingSteam ? "Installing…" : "Install Windows Steam") {
                        viewModel.installWindowsSteam()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accentBlue)
                    .disabled(viewModel.isInstallingSteam || !viewModel.runtimeStatus.isReady)
                }
            }
            .padding(20)
            .glassCard(cornerRadius: 16)

            Text("Detected ACF Manifests (\(viewModel.steamGames.count))")
                .font(.headline)
                .foregroundStyle(.white)

            if viewModel.steamGames.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.system(size: 32))
                        .foregroundStyle(.white.opacity(0.35))
                    Text("No installed Steam games detected yet.")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.6))
                    Text("Install a game inside Windows Steam and it will appear automatically.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.45))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassCard(cornerRadius: 16, opacity: 0.45)
            } else {
                List(viewModel.steamGames) { game in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.name)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("AppID \(game.appID) • \(ByteCountFormatter.string(fromByteCount: game.sizeOnDiskBytes, countStyle: .file))")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Spacer()
                        Text(game.isFullyInstalled ? "Installed" : "Downloading / Updating")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(game.isFullyInstalled ? Theme.accentMint : Theme.accentAmber)
                    }
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
                .glassCard(cornerRadius: 16, opacity: 0.55)
            }
        }
        .padding(24)
    }
}
