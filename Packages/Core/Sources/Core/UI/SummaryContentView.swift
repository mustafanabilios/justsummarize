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
        VStack(alignment: .leading, spacing: Theme.spacing) {
            if let golden = partial.goldenLine, !golden.isEmpty {
                GoldenLineCard(text: golden, language: language)
                    .transition(arrival)
            } else if isStreaming {
                SkeletonBlock(lines: 2)
            }

            if let score = partial.worthScore {
                HStack(spacing: 14) {
                    ScoreGauge(score: score)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Worth reading in full?").font(.headline)
                        VerdictBadge(score: score)
                        if let reason = partial.worthReason, !reason.isEmpty {
                            Text(verbatim: reason)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentLanguage(language)
                        }
                    }
                }
                .card()
                .transition(arrival)
            }

            switcher.padding(.horizontal, -Theme.spacing)

            if mode.showsMedicalNotice {
                Label("Summaries can contain errors. Not medical advice. Verify with the source.", systemImage: "exclamationmark.shield.fill")
                    .font(.footnote.weight(.medium))
                    .card()
                    .transition(arrival)
            }

            if let summary = partial.summary, !summary.isEmpty {
                section("Summary", symbol: "text.alignleft") {
                    Text(verbatim: summary)
                        .font(.body)
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .contentTransition(.interpolate)
                }
            } else if isStreaming {
                SkeletonBlock(lines: 4)
            }

            if !partial.keyPoints.isEmpty {
                section("Key points", symbol: "list.number") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(partial.keyPoints.enumerated()), id: \.offset) { index, point in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(index + 1, format: .number)
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(Theme.accent)
                                    .padding(8)
                                    .background(Theme.accentSoft, in: .circle)
                                Text(verbatim: point)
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
                section("Key terms", symbol: "tag.fill") {
                    FlowLayout {
                        ForEach(Array(partial.keyTerms.enumerated()), id: \.offset) { index, term in
                            Text(verbatim: term)
                                .font(.subheadline)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Theme.surfaceMuted, in: .capsule)
                                .entrance(index)
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : Motion.bouncy, value: partial)
    }

    private var arrival: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .scale(scale: 0.92, anchor: .top).combined(with: .opacity), removal: .opacity)
    }

    private func section(_ title: LocalizedStringKey, symbol: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content()
                // Long reading stays in the standard face.
                .fontDesign(.default)
                .contentLanguage(language)
        }
        .card()
        .scrollDepth()
        .transition(arrival)
    }
}

extension SummaryContentView where Switcher == EmptyView {
    public init(partial: PartialSummary, language: String, mode: SummaryMode, isStreaming: Bool = false) {
        self.init(partial: partial, language: language, mode: mode, isStreaming: isStreaming) { EmptyView() }
    }
}
