import Core
import SwiftUI

/// Processing and result share one screen: the page is condensed in one scene, then the
/// summary it produced takes its place.
struct JobScreen: View {
    let job: SummaryJob
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var paywall: PaywallReason?
    @State private var isRevealed = false

    /// The scene covers the whole run, up to the moment it hands over to the summary.
    private var showsScene: Bool {
        switch job.phase {
        case .idle, .reading, .summarizing: true
        case .done: !isRevealed
        case .needsConsent, .paywall, .failed: false
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if showsScene {
                    CondenseScene(job: job) { isRevealed = true }
                        .transition(reduceMotion ? .opacity : .scale(scale: 1.18).combined(with: .opacity))
                        .toolbarColorScheme(.dark, for: .navigationBar)
                } else if job.phase == .done, let summary = job.summary {
                    SummaryScreen(summary: summary)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                } else {
                    blocked
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.62, dampingFraction: 0.84), value: showsScene)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        job.cancel()
                        dismiss()
                    }
                    .accessibilityIdentifier("job.close")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .paywallSheet($paywall) {
            // Resume automatically once there are credits again.
            if SharedContainer.credits.canSummarize() { job.start() }
        }
        .task {
            if job.phase == .idle { job.start() }
        }
        .onChange(of: job.phase, initial: true) { _, phase in
            if case .paywall(let reason) = phase { paywall = reason }
            if phase == .reading { isRevealed = false }
        }
    }

    /// Anything that stops the run and needs the reader.
    private var blocked: some View {
        ScrollView {
            VStack(spacing: Theme.spacing) {
                switch job.phase {
                case .needsConsent(let blocker):
                    CloudConsentCard(blocker: blocker, allow: job.allowCloudAndRetry, onDeviceOnly: job.stayOnDevice)
                case .paywall(let reason):
                    VStack(spacing: 16) {
                        CreditGlyph()
                            .fill(Theme.goldFill)
                            .frame(width: 44, height: 32)
                            .accessibilityHidden(true)
                        Text("You’re out of credits")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                        Text("Add a pack and this summary starts right away.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.center)
                        Button("Add credits") { paywall = reason }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .card()
                    .entrance(0)
                case .failed(let error):
                    ErrorCard(error: error, retry: job.start, cloudRetry: job.retryInCloud)
                    Text("Nothing was charged.")
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                case .idle, .reading, .summarizing, .done:
                    EmptyView()
                }
            }
            .padding(Theme.spacing)
        }
        .pageBackground()
    }
}
