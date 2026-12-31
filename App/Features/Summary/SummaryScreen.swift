import Core
import StoreKit
import SwiftData
import SwiftUI
import UIKit

struct SummaryLoader: View {
    let id: UUID
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context

    var body: some View {
        let summary = SummaryStore.find(id, in: context)
        let job = model.briefJob?.id == id ? model.briefJob : nil
        // One view for a brief being written and the same brief once saved, so the page stays as it is.
        // A brief synced from another iPhone has no archive here and opens as a plain summary.
        if let brief = summary == nil ? job?.draft : BriefArchive.brief(for: id) {
            BriefScreen(id: id, summary: summary, brief: brief, job: job)
        } else if let summary {
            SummaryScreen(summary: summary)
        } else {
            ContentUnavailableView("This summary no longer exists.", systemImage: "trash")
        }
    }
}

struct SummaryScreen: View {
    private enum Sheet: String, Identifiable {
        case ask, flashcards, shareCard
        var id: String { rawValue }
    }

    private struct ExportedFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    let summary: Summary
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @State private var sheet: Sheet?
    @State private var paywall: PaywallReason?
    @State private var rejob: SummaryJob?
    @State private var exported: ExportedFile?
    @State private var didCopy = false
    @State private var copies = 0
    @State private var isConfirmingDelete = false

    private var isRegenerating: Bool { rejob?.isRunning == true }
    private var shownPartial: PartialSummary {
        if let rejob, rejob.isRunning { return rejob.partial }
        return PartialSummary(summary.result)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header.entrance(0)
                if let rejob { status(for: rejob) }
                SummaryContentView(partial: shownPartial, language: isRegenerating ? (rejob?.language ?? summary.languageCode) : summary.languageCode,
                                   mode: rejob?.isRunning == true ? (rejob?.options.mode ?? summary.mode) : summary.mode,
                                   isStreaming: isRegenerating) {
                    ChipBar(values: SummaryMode.allCases,
                            selection: isRegenerating ? (rejob?.options.mode ?? summary.mode) : summary.mode,
                            style: .quiet, title: \.titleKey, symbol: { $0.symbol }) { regenerate(mode: $0, length: summary.length) }
                        .disabled(isRegenerating)
                }
            }
            .padding(Theme.spacing)
        }
        .pageBackground()
        .safeAreaInset(edge: .bottom) { actionBar }
        .toolbar { toolbar }
        .sheet(item: $sheet) { value in
            switch value {
            case .ask: AskView(summary: summary)
            case .flashcards: FlashcardsView(summary: summary)
            case .shareCard: ShareCardSheet(summary: summary, onShare: didShare)
            }
        }
        .sheet(item: $exported) { file in
            ActivityView(items: [file.url]) { completed in
                if completed { didShare() }
            }
            .presentationDetents([.medium, .large])
        }
        .paywallSheet($paywall)
        .confirmationDialog("Delete this summary?", isPresented: $isConfirmingDelete) {
            Button("Delete", role: .destructive) {
                dismiss()
                SummaryStore.delete(summary, in: context)
            }
        }
        .onDisappear { rejob?.cancel() }
        .onChange(of: rejob?.phase) { _, phase in
            if phase == .done { model.refreshUsage() }
            if case .paywall = phase { paywall = .outOfCredits }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: summary.title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(4)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 16) {
                EngineBadge(summary.engine, isPlain: true)
                if let url = summary.sourceURL {
                    Link(destination: url) {
                        Label(url.host ?? localized("Source"), systemImage: "arrow.up.forward")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .lineLimit(1)
                    }
                    .frame(minHeight: 44)
                }
            }
        }
    }

    @ViewBuilder
    private func status(for job: SummaryJob) -> some View {
        switch job.phase {
        case .reading, .summarizing:
            StageHeader(phase: job.phase, progress: job.progress, kind: job.expectedKind)
        case .needsConsent(let blocker):
            CloudConsentCard(blocker: blocker, allow: job.allowCloudAndRetry, onDeviceOnly: job.stayOnDevice)
        case .failed(let error):
            ErrorCard(error: error, retry: job.start, cloudRetry: job.retryInCloud)
        case .idle, .done, .paywall:
            EmptyView()
        }
    }

    /// One quiet glass bar for the five actions, instead of five separate tiles.
    private var actionBar: some View {
        HStack(spacing: 0) {
            action("Ask", symbol: "bubble.left.and.text.bubble.right") { sheet = .ask }
                .accessibilityIdentifier("summary.ask")
            action("Flashcards", symbol: "rectangle.on.rectangle.angled") {
                sheet = .flashcards
            }
            action("Share Card", symbol: "square.and.arrow.up.on.square") { sheet = .shareCard }
            Menu {
                ShareLink(item: plainText) { Label("Share as text", systemImage: "text.alignleft") }
                ShareLink(item: markdown) { Label("Share as Markdown", systemImage: "number") }
                Button("Export PDF", systemImage: "doc.richtext") { exportPDF() }
            } label: {
                actionLabel("Export", symbol: "square.and.arrow.up")
            }
            action(didCopy ? "Copied" : "Copy", symbol: didCopy ? "checkmark" : "doc.on.doc", tint: didCopy ? Theme.accent : Theme.inkSecondary) { copy() }
        }
        .padding(.horizontal, 6)
        .glassSurface(Capsule(), interactive: false)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .sensoryFeedback(.success, trigger: copies)
        .disabled(isRegenerating)
    }

    private func action(_ title: LocalizedStringKey, symbol: String, tint: Color = Theme.inkSecondary,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) { actionLabel(title, symbol: symbol, tint: tint) }
            .buttonStyle(PressableButtonStyle(scale: 0.9))
    }

    private func actionLabel(_ title: LocalizedStringKey, symbol: String, tint: Color = Theme.inkSecondary) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.body)
                .frame(height: 22)
                .contentTransition(.symbolEffect(.replace))
            Text(title)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .foregroundStyle(tint)
        .contentShape(.rect)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                summary.isFavorite.toggle()
                try? context.save()
            } label: {
                Image(systemName: summary.isFavorite ? "heart.fill" : "heart")
                    .symbolEffect(.bounce.up, value: summary.isFavorite)
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(summary.isFavorite ? Theme.favorite : Theme.inkSecondary)
            }
            .accessibilityLabel(summary.isFavorite ? "Remove from favorites" : "Add to favorites")
            .sensoryFeedback(.impact, trigger: summary.isFavorite)
            Menu {
                Section {
                    Picker("Length", selection: Binding(get: { summary.length }, set: { regenerate(mode: summary.mode, length: $0) })) {
                        ForEach(SummaryLength.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                    }
                } footer: {
                    if !model.isUnlimited { Text(redoNote) }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(Theme.inkSecondary)
            }
            .accessibilityLabel("More")
        }
    }

    /// Style and length changes are free a few times per summary.
    private var redoNote: String {
        _ = model.usageRevision
        let left = model.credits.redosLeft(for: summary.id)
        return left > 0 ? String(localized: "Free changes left: \(left)") : localized("Each change now uses 1 credit")
    }

    private var plainText: String {
        SummaryExporter.plainText(title: summary.title, result: summary.result, sourceURL: summary.sourceURL, labels: .current)
    }

    private var markdown: String {
        SummaryExporter.markdown(title: summary.title, result: summary.result, sourceURL: summary.sourceURL, labels: .current)
    }

    private func regenerate(mode: SummaryMode, length: SummaryLength) {
        guard mode != summary.mode || length != summary.length, !isRegenerating else { return }
        guard model.credits.canSummarize(redoing: summary.id) || model.isUnlimited else {
            paywall = .outOfCredits
            return
        }
        var options = model.settings.defaultOptions
        options.mode = mode
        options.length = length
        let job = SummaryJob(input: .raw(summary.source?.text ?? summary.summaryText), options: options, context: context,
                             settings: model.settings, credits: model.credits, existing: summary)
        rejob = job
        job.start()
    }

    private func copy() {
        UIPasteboard.general.string = plainText
        copies += 1
        withAnimation(Motion.playful) { didCopy = true }
        didShare()
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(Motion.snappy) { didCopy = false }
        }
    }

    private func exportPDF() {
        if let url = try? PDFExporter.export(title: summary.title, result: summary.result, language: summary.languageCode,
                                             sourceURL: summary.sourceURL, labels: .current) {
            exported = ExportedFile(url: url)
        }
    }

    private func didShare() {
        model.settings.hasSharedOrCopied = true
        if model.settings.shouldAskForReview {
            model.settings.reviewAsked = true
            requestReview()
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let onComplete: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        let onComplete = onComplete
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onComplete(completed)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
