import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .ignoresSafeArea()

            NavigationSplitView {
                SidebarView(viewModel: viewModel)
                    .navigationSplitViewColumnWidth(min: 200, ideal: 225, max: 260)
            } detail: {
                VStack(spacing: 0) {
                    if let message = viewModel.bannerMessage {
                        statusBanner(message: message, isError: viewModel.bannerIsError)
                            .padding(.horizontal, 24)
                            .padding(.top, 16)
                    }

                    Group {
                        switch viewModel.selectedSection {
                        case .library:
                            LibraryGridView(viewModel: viewModel)
                        case .steam:
                            SteamView(viewModel: viewModel)
                        case .activity:
                            ActivityLogView(viewModel: viewModel)
                        case .settings:
                            SettingsView(viewModel: viewModel)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .background(Color.clear)
            }

            if viewModel.isDropTargeted {
                DropOverlayView()
                    .transition(.opacity)
            }

            if viewModel.isBootstrapping {
                BootstrapOverlayView(progress: viewModel.bootstrapProgress)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.isDropTargeted)
        .animation(.easeInOut(duration: 0.25), value: viewModel.isBootstrapping)
        .onDrop(of: [UTType.fileURL], isTargeted: $viewModel.isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private func statusBanner(message: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Theme.accentCoral : Theme.accentMint)
            Text(message)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.92))
            Spacer()
            Button {
                viewModel.bannerMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassCard(cornerRadius: 12, opacity: 0.85)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var accepted = false
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            accepted = true
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                var resolvedURL: URL?
                if let data = item as? Data {
                    resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolvedURL = url
                }
                guard let url = resolvedURL else { return }
                Task { @MainActor in
                    viewModel.handleDroppedURLs([url])
                }
            }
        }
        return accepted
    }
}

private struct DropOverlayView: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(Theme.accentGradient)
                Text("Drop Windows Executable (.exe)")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                Text("DruNkAfoNwiNe will detect architecture, installer type, and optimal rendering rules automatically.")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            .padding(40)
            .glassCard(cornerRadius: 24, opacity: 0.9)
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Theme.accentCyan, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            )
        }
    }
}
