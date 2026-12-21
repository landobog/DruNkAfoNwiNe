import DruNkAfoNwiNeCore
import Glur
import SwiftUI

struct GameCardView: View {
    let game: GameEntry
    let isRunning: Bool
    let isRepairing: Bool
    let onLaunch: () -> Void
    let onRepair: () -> Void
    let onCreateShortcut: () -> Void
    let onSelectBackend: (GraphicsBackend) -> Void
    let onRemove: () -> Void

    private var accentColor: Color {
        switch game.resolvedBackend {
        case .dxmt: return Theme.accentMint
        case .dxvk: return Theme.accentCyan
        case .d3dmetal: return Theme.accentAmber
        case .wined3d, .auto: return Theme.accentBlue
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Progressive glass header powered by Glur (applied to SwiftUI-drawn artwork, not ScrollView).
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [accentColor.opacity(0.35), Theme.cardSurface],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(alignment: .topTrailing) {
                    Image(systemName: game.isSteamGame ? "cloud.fill" : (game.source == .installer ? "shippingbox.fill" : "gamecontroller.fill"))
                        .font(.system(size: 56))
                        .foregroundStyle(.white.opacity(0.10))
                        .padding(14)
                }
                .glur(radius: 10, offset: 0.35, interpolation: 0.45, direction: .down)
                .clipped()

                HStack {
                    badge(game.resolvedBackend.shortLabel, color: accentColor)
                    if game.architecture.is32Bit {
                        badge("WOW64", color: Theme.accentAmber)
                    } else if game.isSteamGame {
                        badge("STEAM", color: Theme.accentCyan)
                    }
                    Spacer()
                }
                .padding(12)
            }
            .frame(height: 112)

            VStack(alignment: .leading, spacing: 10) {
                Text(game.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(subtitleText)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Button(action: onLaunch) {
                        HStack(spacing: 6) {
                            Image(systemName: isRunning ? "hourglass" : "play.fill")
                            Text(isRunning ? "Running" : (game.source == .installer ? "Run Setup" : "Play"))
                        }
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accentCyan)
                    .disabled(isRunning || isRepairing)

                    Menu {
                        Button {
                            onRepair()
                        } label: {
                            Label("Repair Game (Self-Heal)", systemImage: "wrench.and.screwdriver.fill")
                        }

                        Button {
                            onCreateShortcut()
                        } label: {
                            Label("Create .app Shortcut", systemImage: "app.badge.plus")
                        }

                        Divider()

                        Menu("Graphics Backend") {
                            ForEach(GraphicsBackend.allCases) { backend in
                                Button {
                                    onSelectBackend(backend)
                                } label: {
                                    if game.backend == backend {
                                        Label(backend.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(backend.displayName)
                                    }
                                }
                            }
                        }

                        Divider()

                        Button(role: .destructive, action: onRemove) {
                            Label("Remove from Library", systemImage: "trash")
                        }
                    } label: {
                        if isRepairing {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 28, height: 28)
                        } else {
                            Image(systemName: "ellipsis.circle")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 28, height: 28)
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
            .padding(14)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glassCard(cornerRadius: 16, opacity: 0.72)
    }

    private var subtitleText: String {
        if let appID = game.steamAppID {
            return "Steam AppID \(appID)"
        }
        if let note = game.appliedProfileNotes {
            return note
        }
        return game.architecture.displayName
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.16), in: Capsule())
    }
}
