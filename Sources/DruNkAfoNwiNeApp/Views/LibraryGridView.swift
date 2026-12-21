import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct LibraryGridView: View {
    @ObservedObject var viewModel: AppViewModel

    private let columns = [
        GridItem(.adaptive(minimum: 250, maximum: 320), spacing: 18)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                LazyVGrid(columns: columns, spacing: 18) {
                    if !viewModel.isSteamInstalled {
                        installSteamTile
                    }

                    ForEach(viewModel.filteredGames) { game in
                        GameCardView(
                            game: game,
                            isRunning: viewModel.activeGameIDs.contains(game.id),
                            isRepairing: viewModel.repairInProgressIDs.contains(game.id),
                            onLaunch: { viewModel.launch(game) },
                            onRepair: { viewModel.repair(game) },
                            onCreateShortcut: { viewModel.createShortcut(for: game) },
                            onSelectBackend: { viewModel.updateBackend($0, for: game) },
                            onRemove: { viewModel.removeGame(game) }
                        )
                    }

                    dropPlaceholderTile
                }
            }
            .padding(24)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Game Library")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
                Text("Drop any 32-bit or 64-bit Windows .exe to configure automatically.")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.6))
            }

            Spacer()

            TextField("Search games…", text: $viewModel.searchQuery)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)

            Button {
                pickExecutable()
            } label: {
                Label("Add .exe", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accentCyan)
        }
    }

    private var installSteamTile: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 32))
                .foregroundStyle(Theme.accentGradient)

            Text("Install Windows Steam")
                .font(.headline)
                .foregroundStyle(.white)

            Text("One-click deployment with CEF crash-prevention flags (-no-sandbox -cef-disable-gpu) and live ACF game detection.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(3)

            Spacer()

            Button {
                viewModel.installWindowsSteam()
            } label: {
                HStack {
                    if viewModel.isInstallingSteam {
                        ProgressView().controlSize(.small)
                    }
                    Text(viewModel.isInstallingSteam ? "Installing…" : "Install Steam")
                        .font(.callout.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accentBlue)
            .disabled(viewModel.isInstallingSteam || !viewModel.runtimeStatus.isReady)
        }
        .padding(16)
        .frame(minHeight: 224)
        .glassCard(cornerRadius: 16, opacity: 0.72)
    }

    private var dropPlaceholderTile: some View {
        Button {
            pickExecutable()
        } label: {
            VStack(spacing: 10) {
                Image(systemName: "plus.square.dashed")
                    .font(.system(size: 32))
                    .foregroundStyle(Theme.accentCyan.opacity(0.8))
                Text("Drop .exe Here")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.85))
                Text("Or click to browse")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity, minHeight: 224)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            )
        }
        .buttonStyle(.plain)
    }

    private func pickExecutable() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "exe") ?? .data]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            viewModel.handleDroppedURLs(panel.urls)
        }
    }
}
