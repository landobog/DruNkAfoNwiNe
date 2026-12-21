import SwiftUI

struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DruNkAfoNwiNe")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.accentGradient)
                Text("32-Bit & Steam Engine")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(.horizontal, 16)
            .padding(.top, 28)

            VStack(spacing: 4) {
                ForEach(SidebarSection.allCases) { section in
                    Button {
                        viewModel.selectedSection = section
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: section.systemImage)
                                .frame(width: 18)
                            Text(section.rawValue)
                                .font(.body.weight(.medium))
                            Spacer()
                            if section == .library && !viewModel.games.isEmpty {
                                Text("\(viewModel.games.count)")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.1), in: Capsule())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(viewModel.selectedSection == section ? .white : .white.opacity(0.68))
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(viewModel.selectedSection == section ? Theme.accentCyan.opacity(0.18) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            engineStatusCard
                .padding(12)
        }
        .background(Theme.canvasTop.opacity(0.92))
    }

    private var engineStatusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(viewModel.runtimeStatus.isReady ? Theme.accentMint : Theme.accentAmber)
                    .frame(width: 8, height: 8)
                Text(viewModel.runtimeStatus.isReady ? "Engine Ready" : "Engine Missing")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
            }

            if let version = viewModel.runtimeStatus.wineVersion {
                Text("Wine-WOW64 \(version)")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.65))
            }

            HStack(spacing: 6) {
                statusPill("DXVK", active: viewModel.runtimeStatus.dxvkInstalled)
                statusPill("DXMT", active: viewModel.runtimeStatus.dxmtInstalled)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 12, opacity: 0.55)
    }

    private func statusPill(_ label: String, active: Bool) -> some View {
        Text(label)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(active ? Theme.accentCyan : .white.opacity(0.4))
            .background(
                Capsule()
                    .fill(active ? Theme.accentCyan.opacity(0.15) : Color.white.opacity(0.06))
            )
    }
}
