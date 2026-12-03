import Core
import SwiftData
import SwiftUI

struct FlashcardsView: View {
    let summary: Summary
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var isFlipped = false
    @State private var drag: CGSize = .zero
    @State private var known = 0
    @State private var count = 8
    @State private var isGenerating = false
    @State private var error: AppError?
    @State private var needsConsent = false
    @State private var task: Task<Void, Never>?

    private var cards: [Flashcard] { summary.flashcards.sorted { $0.order < $1.order } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if cards.isEmpty {
                    setup
                } else if index >= cards.count {
                    finished
                } else {
                    ProgressView(value: Double(index), total: Double(cards.count))
                        .tint(Theme.accent)
                        .animation(Motion.bouncy, value: index)
                    deck
                    HStack(spacing: 16) {
                        Button("Again", systemImage: "arrow.counterclockwise") { advance(knewIt: false) }
                            .buttonStyle(.glass)
                        Button("Got it", systemImage: "checkmark") { advance(knewIt: true) }
                            .buttonStyle(.glassProminent)
                            .tint(Theme.accentFill)
                    }
                    .controlSize(.large)
                }
            }
            .padding(Theme.spacing)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .pageBackground()
            .navigationTitle("Flashcards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isFlipped)
        .sensoryFeedback(.selection, trigger: index)
        .onDisappear { task?.cancel() }
    }

    private var setup: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "rectangle.on.rectangle.angled")
                    .font(.largeTitle)
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.breathe, isActive: isGenerating)
                    .entrance(0)
                Stepper("\(count) cards", value: $count, in: 5...15)
                    .card()
                    .disabled(isGenerating)
                    .entrance(1)
                if needsConsent {
                    CloudConsentCard(blocker: .userPrefersCloud, allow: {
                        model.settings.hasCloudConsent = true
                        needsConsent = false
                        generate()
                    }, onDeviceOnly: { needsConsent = false })
                } else if let error {
                    ErrorCard(error: error, retry: generate)
                } else {
                    Button {
                        generate()
                    } label: {
                        if isGenerating { ProgressView() } else { Text("Make flashcards") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isGenerating)
                    .entrance(2)
                }
                if isGenerating { SkeletonBlock(lines: 4) }
            }
        }
    }

    private var deck: some View {
        ZStack {
            ForEach(Array(cards.enumerated().filter { $0.offset >= index && $0.offset < index + 3 }.reversed()), id: \.element.id) { offset, card in
                let depth = offset - index
                let isTop = depth == 0
                CardFace(card: card, isFlipped: isTop && isFlipped, language: summary.languageCode, reduceMotion: reduceMotion)
                    .scaleEffect(1 - CGFloat(depth) * 0.05)
                    .offset(y: CGFloat(depth) * 16)
                    .offset(isTop ? drag : .zero)
                    .rotationEffect(.degrees(isTop && !reduceMotion ? Double(drag.width / 18) : 0))
                    .overlay(alignment: .top) { if isTop { verdictHint } }
                    .allowsHitTesting(isTop)
                    .accessibilityHidden(!isTop)
                    .onTapGesture { withAnimation(reduceMotion ? .none : Motion.playful) { isFlipped.toggle() } }
                    .gesture(DragGesture()
                        .onChanged { drag = $0.translation }
                        .onEnded { value in
                            if abs(value.translation.width) > 100 {
                                advance(knewIt: value.translation.width > 0)
                            } else {
                                withAnimation(Motion.playful) { drag = .zero }
                            }
                        })
            }
        }
        .frame(maxHeight: .infinity)
        // Swiping is physical, so it must not flip with the layout direction.
        .environment(\.layoutDirection, .leftToRight)
    }

    private var verdictHint: some View {
        Image(systemName: drag.width >= 0 ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
            .font(.largeTitle)
            .foregroundStyle(drag.width >= 0 ? Theme.accent : Theme.gold)
            .opacity(min(1, Double(abs(drag.width)) / 100))
            .scaleEffect(min(1.4, abs(drag.width) / 80))
            .padding(.top, 24)
            .accessibilityHidden(true)
    }

    private var finished: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce.up.byLayer, value: known)
                .entrance(0)
            Text("Deck complete").font(.title.weight(.bold)).entrance(1)
            Text("You knew \(known) of \(cards.count).").foregroundStyle(.secondary).entrance(2)
            Spacer()
            Button("Review again") {
                withAnimation(Motion.bouncy) {
                    index = 0
                    known = 0
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private func advance(knewIt: Bool) {
        withAnimation(reduceMotion ? .none : Motion.snappy) {
            drag = CGSize(width: knewIt ? 520 : -520, height: 40)
        } completion: {
            if knewIt { known += 1 }
            isFlipped = false
            drag = .zero
            withAnimation(Motion.bouncy) { index += 1 }
        }
    }

    private func generate() {
        error = nil
        let text = ([summary.goldenLine, summary.summaryText] + summary.keyPoints).joined(separator: "\n")
        let engine: any SummarizationEngine
        do {
            engine = try EngineProvider.followUpEngine(sample: text, language: summary.languageCode, settings: model.settings)
        } catch AppError.consentRequired {
            needsConsent = true
            return
        } catch {
            self.error = error as? AppError ?? .generationFailed
            return
        }
        isGenerating = true
        task = Task {
            defer { isGenerating = false }
            do {
                let drafts = try await engine.flashcards(from: text, count: count, language: summary.languageCode)
                try Task.checkCancellation()
                guard !drafts.isEmpty, summary.modelContext != nil else { throw AppError.generationFailed }
                for (order, draft) in drafts.enumerated() {
                    let card = Flashcard(question: draft.question, answer: draft.answer, order: order)
                    context.insert(card)
                    card.summary = summary
                }
                try? context.save()
            } catch is CancellationError {
            } catch {
                self.error = error as? AppError ?? .generationFailed
            }
        }
    }
}

private struct CardFace: View {
    let card: Flashcard
    let isFlipped: Bool
    let language: String
    let reduceMotion: Bool

    var body: some View {
        ZStack {
            face(card.question, label: "Question", tint: Theme.accent)
                .opacity(isFlipped ? 0 : 1)
            face(card.answer, label: "Answer", tint: Theme.gold)
                .opacity(isFlipped ? 1 : 0)
                .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (0, 1, 0))
        }
        .rotation3DEffect(.degrees(isFlipped && !reduceMotion ? 180 : 0), axis: (0, 1, 0), perspective: 0.4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: isFlipped ? card.answer : card.question))
        .accessibilityHint("Double tap to flip")
        .accessibilityAddTraits(.isButton)
    }

    private func face(_ text: String, label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 16) {
            Text(label).font(.caption.weight(.bold)).foregroundStyle(tint)
            ScrollView {
                Text(verbatim: text)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .contentLanguage(language)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: 380)
        .foregroundStyle(Theme.ink)
        .background(Theme.surface, in: .rect(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(tint.opacity(0.5), lineWidth: 1.5))
        .shadow(color: Theme.shadow, radius: 14, y: 8)
    }
}
