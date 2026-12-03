import SwiftUI

/// Determinate steps: Reading → Summarizing → Done. The highlight slides between them.
public struct StageHeader: View {
    private let phase: SummaryJob.Phase
    private let progress: Double
    private let kind: SourceKind
    @Namespace private var namespace

    public init(phase: SummaryJob.Phase, progress: Double, kind: SourceKind) {
        self.phase = phase
        self.progress = progress
        self.kind = kind
    }

    private var step: Int {
        switch phase {
        case .summarizing: 1
        case .done: 2
        default: 0
        }
    }

    private var overall: Double {
        switch step {
        case 2: 1
        case 1: 0.35 + 0.6 * progress
        default: 0.18
        }
    }

    public var body: some View {
        VStack(spacing: 14) {
            Image(systemName: step == 2 ? "checkmark.circle.fill" : kind.symbol)
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
                .contentTransition(.symbolEffect(.replace.downUp))
                // A system symbol effect that runs only while work is in flight.
                .symbolEffect(.breathe, isActive: phase == .reading || phase == .summarizing)
                .frame(height: 48)
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                ForEach(Array(["Reading…", "Summarizing…", "Done"].enumerated()), id: \.offset) { index, title in
                    Text(LocalizedStringKey(title))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(index == step ? Theme.onAccent : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background {
                            if index == step {
                                Capsule().fill(Theme.accentFill).matchedGeometryEffect(id: "stage", in: namespace)
                            }
                        }
                }
            }
            ProgressView(value: min(1, overall))
                .tint(Theme.accent)
        }
        .padding(Theme.spacing)
        .glassSurface()
        .animation(Motion.bouncy, value: step)
        .animation(Motion.gentle, value: overall)
        .sensoryFeedback(.success, trigger: step) { _, new in new == 2 }
        .accessibilityElement(children: .combine)
    }
}

public struct ErrorCard: View {
    private let error: AppError
    private let retry: () -> Void
    private let cloudRetry: (() -> Void)?
    @State private var attempts = 0

    public init(error: AppError, retry: @escaping () -> Void, cloudRetry: (() -> Void)? = nil) {
        self.error = error
        self.retry = retry
        self.cloudRetry = cloudRetry
    }

    public var body: some View {
        VStack(spacing: 16) {
            Image(systemName: error == .offline ? "wifi.slash" : "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.gold)
                .symbolEffect(.wiggle, value: attempts)
                .accessibilityHidden(true)
            Text(verbatim: error.message)
                .font(.headline)
                .multilineTextAlignment(.center)
            Button("Try again") {
                attempts += 1
                retry()
            }
            .buttonStyle(PrimaryButtonStyle())
            if error.offersCloudFallback, let cloudRetry {
                Button("Try with cloud processing", action: cloudRetry)
                    .foregroundStyle(Theme.accent)
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity)
        .card()
        .shake(trigger: attempts)
        .onAppear { attempts += 1 }
        .sensoryFeedback(.error, trigger: error)
    }
}

/// Shown once, before the first cloud request.
public struct CloudConsentCard: View {
    private let blocker: OnDeviceBlocker
    private let allow: () -> Void
    private let onDeviceOnly: () -> Void

    public init(blocker: OnDeviceBlocker, allow: @escaping () -> Void, onDeviceOnly: @escaping () -> Void) {
        self.blocker = blocker
        self.allow = allow
        self.onDeviceOnly = onDeviceOnly
    }

    public var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.icloud.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
                .symbolEffect(.bounce, value: blocker)
                .accessibilityHidden(true)
                .entrance(0)
            Text("Allow cloud processing?")
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
                .entrance(1)
            Text("To summarize this, the text will be sent to our secure server and processed by Google Gemini. We don’t store it, and it isn’t used to train models. Google may keep it for a limited time to detect abuse.")
                .multilineTextAlignment(.center)
                .entrance(2)
            Text(verbatim: localized(blocker.messageKey))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .entrance(3)
            Button("Allow", action: allow)
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("consent.allow")
                .entrance(4)
            Button("Use on-device only", action: onDeviceOnly)
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
                .entrance(5)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}
