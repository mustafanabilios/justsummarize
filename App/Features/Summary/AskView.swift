import Core
import SwiftData
import SwiftUI

struct AskView: View {
    let summary: Summary
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var question = ""
    @State private var isThinking = false
    @State private var error: AppError?
    @State private var pending: String?
    @State private var needsConsent = false
    @State private var paywall: PaywallReason?
    @State private var task: Task<Void, Never>?
    @State private var left = CreditRules.questionsPerCredit
    @State private var isOfferingMore = false

    private var messages: [ChatMessage] { summary.messages.sorted { $0.createdAt < $1.createdAt } }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if messages.isEmpty, pending == nil { suggestions }
                        ForEach(messages) { message in
                            Bubble(text: message.text, isUser: message.isUser, quotes: message.quotes, language: summary.languageCode)
                                .id(message.id)
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.7, anchor: message.isUser ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
                        }
                        if let pending {
                            Bubble(text: pending, isUser: true, quotes: [], language: summary.languageCode)
                        }
                        if isThinking {
                            HStack {
                                Image(systemName: "ellipsis")
                                    .font(.title)
                                    .foregroundStyle(Theme.accent)
                                    .symbolEffect(.variableColor.iterative, isActive: isThinking && !reduceMotion)
                                    .padding(.horizontal, 16)
                                    .frame(minHeight: 44)
                                    .background(Theme.surface, in: .capsule)
                                Spacer()
                            }
                            .accessibilityLabel("Thinking")
                            .id("thinking")
                        }
                        if needsConsent {
                            CloudConsentCard(blocker: .userPrefersCloud, allow: {
                                model.settings.hasCloudConsent = true
                                needsConsent = false
                                send(question)
                            }, onDeviceOnly: { needsConsent = false })
                        }
                        if let error {
                            ErrorCard(error: error, retry: { send(question) })
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(Theme.spacing)
                    .animation(reduceMotion ? nil : Motion.bouncy, value: messages.count)
                    .animation(reduceMotion ? nil : Motion.bouncy, value: isThinking)
                }
                .onChange(of: messages.count) { _, _ in withAnimation(Motion.gentle) { proxy.scrollTo("bottom") } }
                .onChange(of: isThinking) { _, _ in withAnimation(Motion.gentle) { proxy.scrollTo("bottom") } }
            }
            .safeAreaInset(edge: .bottom) { composer }
            .pageBackground()
            .navigationTitle("Ask")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .paywallSheet($paywall)
        .confirmationDialog("Use 1 credit for \(CreditRules.questionsPerCredit) more questions?", isPresented: $isOfferingMore,
                            titleVisibility: .visible) {
            Button("Use 1 credit") {
                if model.credits.buyQuestions(for: summary.id) {
                    left = model.credits.questionsLeft(for: summary.id)
                    send(question)
                }
            }
        } message: {
            Text("You’ve asked \(CreditRules.questionsPerCredit) questions about this source.")
        }
        .onAppear { left = model.credits.questionsLeft(for: summary.id) }
        .onDisappear { task?.cancel() }
    }

    private var suggestions: some View {
        VStack(spacing: 10) {
            Text("Ask anything about this source.")
                .foregroundStyle(.secondary)
                .entrance(0)
            ForEach(Array(["What is the main argument?", "What should I do next?", "What are the weak points?"].enumerated()), id: \.offset) { index, key in
                Button {
                    send(localized(key))
                } label: {
                    Text(LocalizedStringKey(key))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .glassSurface(Capsule(), interactive: true)
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("ask.suggestion")
                .entrance(index + 1)
            }
        }
        .padding(.vertical, 24)
    }

    private var composer: some View {
        VStack(spacing: 6) {
            if !model.isUnlimited, left <= 5 {
                Text("Questions left for this source: \(left)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Your question", text: $question, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(12)
                    .glassSurface(RoundedRectangle(cornerRadius: 20))
                Button {
                    send(question)
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.largeTitle)
                        .symbolEffect(.bounce, value: messages.count)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.85))
                .disabled(question.trimmingCharacters(in: .whitespaces).isEmpty || isThinking)
                .accessibilityLabel("Send")
            }
        }
        .padding(.horizontal, Theme.spacing)
        .padding(.bottom, 8)
    }

    private func send(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isThinking else { return }
        guard model.credits.canAsk(summary.id) else {
            question = text
            if model.balance > 0 { isOfferingMore = true } else { paywall = .outOfCredits }
            return
        }
        error = nil
        question = text
        let source = summary.source?.text ?? summary.summaryText
        let history = messages.map { AskTurn(isUser: $0.isUser, text: $0.text) }
        let language = LanguageDetector.dominant(text) ?? summary.languageCode
        let engine: any SummarizationEngine
        do {
            engine = try EngineProvider.followUpEngine(sample: source, language: language, settings: model.settings)
        } catch AppError.consentRequired {
            needsConsent = true
            return
        } catch {
            self.error = error as? AppError ?? .generationFailed
            return
        }
        pending = text
        question = ""
        isThinking = true
        task = Task {
            defer {
                isThinking = false
                pending = nil
            }
            do {
                let answer = try await engine.answer(question: text, source: source, history: history, language: language)
                try Task.checkCancellation()
                guard summary.modelContext != nil else { return }
                let mine = ChatMessage(isUser: true, text: text)
                let reply = ChatMessage(isUser: false, text: answer.answer, quotes: answer.quotes)
                context.insert(mine)
                context.insert(reply)
                mine.summary = summary
                reply.summary = summary
                try? context.save()
                model.credits.recordQuestion(summary.id)
                left = model.credits.questionsLeft(for: summary.id)
            } catch is CancellationError {
            } catch {
                question = text
                self.error = error as? AppError ?? .generationFailed
            }
        }
    }
}

private struct Bubble: View {
    let text: String
    let isUser: Bool
    let quotes: [String]
    let language: String

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: text).textSelection(.enabled)
                ForEach(quotes, id: \.self) { quote in
                    HStack(spacing: 8) {
                        Capsule().fill(Theme.goldFill).frame(width: 3)
                        Text(verbatim: "“\(quote)”").font(.footnote).italic()
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .foregroundStyle(isUser ? Theme.onAccent : Theme.ink)
            .background(isUser ? Theme.accentFill : Theme.surface, in: .rect(cornerRadius: 20, style: .continuous))
            if !isUser { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
    }
}
