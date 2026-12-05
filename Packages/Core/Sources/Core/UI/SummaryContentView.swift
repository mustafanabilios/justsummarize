import SwiftUI

/// Golden Line, score, summary, points and terms. It renders partial results as they
/// stream in, so the same view is both the processing screen and the finished one.
public struct SummaryContentView<Switcher: View>: View {
    private let partial: PartialSummary
    private let language: String
    private let mode: SummaryMode
    private let isStreaming: Bool
    private let switcher: Switcher
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(partial: PartialSummary, language: String, mode: SummaryMode, isStreaming: Bool = false,
                @ViewBuilder switcher: () -> Switcher) {
        self.partial = partial
        self.language = language
        self.mode = mode
        self.isStreaming = isStreaming
        self.switcher = switcher()
    }

    public var body: some View {
        // A calm reading page: the Golden Line as a pull quote, one quiet verdict row, then a single
        // reading surface for the summary, the points and the terms, divided by hairlines.
        VStack(alignment: .leading, spacing: 22) {
            if let golden = partial.goldenLine, !golden.isEmpty {
                GoldenLineCard(text: golden, language: language)
                    .transition(arrival)
            } else if isStreaming {
                SkeletonBlock(lines: 2, isFramed: false)
            }

            if let score = partial.worthScore {
                worth(score)
                    .transition(arrival)
            }

            switcher.padding(.horizontal, -Theme.spacing)

            if mode.showsMedicalNotice {
                Label("Summaries can contain errors. Not medical advice. Verify with the source.", systemImage: "exclamationmark.shield")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSecondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surfaceMuted, in: .rect(cornerRadius: 14, style: .continuous))
                    .transition(arrival)
            }

            reading
        }
        .animation(reduceMotion ? nil : Motion.bouncy, value: partial)
    }

    private var arrival: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .scale(scale: 0.96, anchor: .top).combined(with: .opacity), removal: .opacity)
    }

    // MARK: Worth reading

    private func worth(_ score: Int) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ScoreGauge(score: score, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                Text("Worth reading in full?")
                    .font(.subheadline.weight(.semibold))
                VerdictBadge(score: score, isPlain: true)
                if let reason = partial.worthReason, !reason.isEmpty {
                    Text(verbatim: reason)
                        .font(.footnote)
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentLanguage(language)
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .accessibilityElement(children: .combine)
    }

    // MARK: Reading surface

    private var hasSummary: Bool { !(partial.summary ?? "").isEmpty }

    private var reading: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let summary = partial.summary, !summary.isEmpty {
                block("Summary") {
                    Text(verbatim: summary)
                        .font(.body)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .contentTransition(.interpolate)
                }
            } else if isStreaming {
                SkeletonBlock(lines: 4, isFramed: false).padding(20)
            }

            if !partial.keyPoints.isEmpty {
                if hasSummary { divider }
                block("Key points") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(partial.keyPoints.enumerated()), id: \.offset) { index, point in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(index + 1, format: .number)
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.accent)
                                    .frame(width: 20, alignment: .leading)
                                Text(verbatim: point)
                                    .lineSpacing(3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                            .entrance(index)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }

            if !partial.keyTerms.isEmpty {
                if hasSummary || !partial.keyPoints.isEmpty { divider }
                block("Key terms") {
                    FlowLayout {
                        ForEach(Array(partial.keyTerms.enumerated()), id: \.offset) { index, term in
                            Text(verbatim: term)
                                .font(.footnote)
                                .foregroundStyle(Theme.inkSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Theme.surfaceMuted, in: .capsule)
                                .entrance(index)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.ink)
        // Flat: a hairline, no shadow, so the text is the only thing that stands out.
        .background(Theme.surface, in: .rect(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.line, lineWidth: 1).allowsHitTesting(false))
        .scrollDepth()
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 1).padding(.horizontal, 20)
    }

    private func block(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSecondary)
                .accessibilityAddTraits(.isHeader)
            content()
                // Long reading stays in the standard face.
                .fontDesign(.default)
                .contentLanguage(language)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(arrival)
    }
}

extension SummaryContentView where Switcher == EmptyView {
    public init(partial: PartialSummary, language: String, mode: SummaryMode, isStreaming: Bool = false) {
        self.init(partial: partial, language: language, mode: mode, isStreaming: isStreaming) { EmptyView() }
    }
}
