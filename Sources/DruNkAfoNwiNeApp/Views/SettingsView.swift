import DruNkAfoNwiNeCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    var updaterController: UpdaterController?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)

                sectionCard("Graphics & Automation") {
                    Picker("Default Backend", selection: $viewModel.settings.defaultBackend) {
                        ForEach(GraphicsBackend.allCases) { backend in
                            Text(backend.displayName).tag(backend)
                        }
                    }
                    .onChange(of: viewModel.settings.defaultBackend) { _, _ in viewModel.saveSettings() }

                    Toggle("Auto-apply Cloud Config Profiles on .exe import", isOn: $viewModel.settings.enableAutoCloudProfiles)
                        .onChange(of: viewModel.settings.enableAutoCloudProfiles) { _, _ in viewModel.saveSettings() }

                    Toggle("Show Metal / DXVK Performance HUD", isOn: $viewModel.settings.enableHUD)
                        .onChange(of: viewModel.settings.enableHUD) { _, _ in viewModel.saveSettings() }
                }

                sectionCard("Endpoints (Optional)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Cloud Compatibility Profiles JSON URL")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                        TextField("https://example.org/profiles.json (uses bundled defaults when blank)", text: $viewModel.settings.cloudProfilesURLString)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { viewModel.saveSettings() }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Custom Runtime Manifest JSON URL")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                        TextField("Leave blank to auto-discover GitHub releases", text: $viewModel.settings.customManifestURLString)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { viewModel.saveSettings() }
                    }
                }

                sectionCard("Runtime & Maintenance") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Wine-WOW64 Engine")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(viewModel.paths.baseDirectory.path)
                                .font(.caption.monospaced())
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Spacer()
                        Button("Open Folder") {
                            viewModel.openInFinder(viewModel.paths.baseDirectory)
                        }
                        Button("Reinstall Engine") {
                            Task { await viewModel.runBootstrap(forceReinstall: true) }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accentCyan)
                    }

                    if let updaterController {
                        Divider()
                        HStack {
                            Text("Application Updates (Sparkle)")
                                .foregroundStyle(.white)
                            Spacer()
                            Button("Check for Updates…") {
                                updaterController.checkForUpdates()
                            }
                            .disabled(!updaterController.canCheckForUpdates)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func sectionCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.accentCyan)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 16, opacity: 0.7)
    }
}
