import SwiftUI

struct ActivityLogView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Diagnostics Log")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Live stdout/stderr stream from background Wine-WOW64 processes.")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Button("Open Logs Folder") {
                    viewModel.openInFinder(viewModel.paths.logsDirectory)
                }
                .buttonStyle(.bordered)
                Button("Clear") {
                    viewModel.logs.removeAll()
                }
                .buttonStyle(.bordered)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(viewModel.logs.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(color(for: line))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                }
                .padding(14)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .glassCard(cornerRadius: 16, opacity: 0.78)
        }
        .padding(24)
    }

    private func color(for line: String) -> Color {
        if line.contains("[ERR]") { return Theme.accentCoral }
        if line.contains("[REPAIR]") { return Theme.accentAmber }
        if line.contains("[STEAM]") { return Theme.accentCyan }
        if line.contains("[BOOTSTRAP]") { return Theme.accentMint }
        return .white.opacity(0.82)
    }
}
