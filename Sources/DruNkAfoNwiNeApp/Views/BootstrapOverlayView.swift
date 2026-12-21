import DruNkAfoNwiNeCore
import SwiftUI

struct BootstrapOverlayView: View {
    let progress: BootstrapProgress

    var body: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "arrow.down.circle.dotted")
                    .font(.system(size: 46))
                    .foregroundStyle(Theme.accentGradient)
                    .symbolEffect(.pulse)

                VStack(spacing: 6) {
                    Text(progress.stage.title)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(progress.message)
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.72))
                        .multilineTextAlignment(.center)
                }

                ProgressView(value: progress.fractionCompleted, total: 1.0)
                    .progressViewStyle(.linear)
                    .tint(Theme.accentCyan)
                    .frame(width: 340)

                Text("\(Int(progress.fractionCompleted * 100))% • Installing into ~/Library/Application Support/DruNkAfoNwiNe")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(36)
            .glassCard(cornerRadius: 24, opacity: 0.94)
        }
    }
}
