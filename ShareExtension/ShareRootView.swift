import Core
import SwiftData
import SwiftUI

struct ShareRootView: View {
    let loader: SharedItemLoader
    let done: () -> Void
    @Environment(\.modelContext) private var context
    @State private var settings = AppSettings.shared
    @State private var input: JobInput?
    @State private var job: SummaryJob?
    @State private var mode: SummaryMode = AppSettings.shared.defaultMode
    @State private var didFailToLoad = false
    @State private var isRevealed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.spacing) {
                    if let job {
                        result(job)
                    } else {
                        picker
                    }
                }
                .padding(Theme.spacing)
                .animation(Motion.bouncy, value: job?.phase)
            }
            .background(AmbientBackground(step: job == nil ? 0 : 1))
            .navigationTitle("JustSummarize")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { LogoTile(size: 30) }
                    .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        job?.cancel()
                        done()
                    }
                }
            }
        }
        .task {
            input = await loader.load()
            didFailToLoad = input == nil
        }
    }

    private var picker: some View {
        VStack(spacing: Theme.spacing) {
            if didFailToLoad {
                Text(verbatim: AppError.unsupportedFile.message).font(.headline).card()
            } else {
                ChipBar(values: SummaryMode.allCases, selection: mode, title: \.titleKey, symbol: { $0.symbol }) { mode = $0 }
                    .padding(.horizontal, -Theme.spacing)
                    .entrance(0)
                Button("Summarize") { start() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(input == nil)
                    .entrance(1)
            }
        }
    }

    private func showsScene(_ job: SummaryJob) -> Bool {
        switch job.phase {
        case .idle, .reading, .summarizing: true
        case .done: !isRevealed
        case .needsConsent, .paywall, .failed: false
        }
    }

    @ViewBuilder
    private func result(_ job: SummaryJob) -> some View {
        if showsScene(job) {
            CondenseScene(job: job, isCompact: true) {
                withAnimation(Motion.bouncy) { isRevealed = true }
            }
            .containerRelativeFrame(.vertical) { height, _ in height * 0.9 }
            .clipShape(.rect(cornerRadius: 30, style: .continuous))
        } else {
            outcome(job)
        }
    }

    @ViewBuilder
    private func outcome(_ job: SummaryJob) -> some View {
        switch job.phase {
        case .idle, .reading, .summarizing, .done:
            if let summary = job.summary, job.phase == .done {
                EngineBadge(summary.engine)
                Label("Saved to your library", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .entrance(0)
            }
            SummaryContentView(partial: job.partial, language: job.language, mode: job.options.mode, isStreaming: job.isRunning)
        case .needsConsent(let blocker):
            CloudConsentCard(blocker: blocker, allow: job.allowCloudAndRetry, onDeviceOnly: job.stayOnDevice)
        case .paywall:
            VStack(spacing: 12) {
                CreditGlyph().fill(Theme.goldFill).frame(width: 44, height: 32).accessibilityHidden(true)
                Text("You’re out of credits. Open JustSummarize to add more.").font(.headline).multilineTextAlignment(.center)
            }
            .card()
            .entrance(0)
        case .failed(let error):
            ErrorCard(error: error, retry: job.start, cloudRetry: job.retryInCloud)
        }
    }

    private func start() {
        guard let input else { return }
        var options = settings.defaultOptions
        options.mode = mode
        let created = SummaryJob(input: input, options: options, context: context)
        isRevealed = false
        job = created
        created.start()
    }
}
