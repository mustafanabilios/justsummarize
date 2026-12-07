import AuthenticationServices
import Core
import SwiftUI

/// The page before the welcome gift: sign in with Apple so the library follows you to every device.
/// Your summaries rise from the page into a cloud, one after another.
struct SignInStep: View {
    let onDone: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = 0
    @State private var cloudPulse = 0
    @State private var isDone = false
    @State private var failed = false

    private static let cards = 3

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                scene
                    .padding(.top, 8)
                VStack(spacing: 10) {
                    RevealText(localized("Keep your summaries safe"), delay: 0.3)
                        .font(.largeTitle.weight(.heavy))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("Sign in with Apple to keep your library in your own iCloud and open it on any of your devices.")
                        .font(.body)
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .entrance(6)
                }
                VStack(alignment: .leading, spacing: 14) {
                    benefit("icloud.fill", "Backed up in your own iCloud", order: 8)
                    benefit("arrow.triangle.2.circlepath", "The same library on every device", order: 9)
                    benefit("lock.fill", "We never see your summaries", order: 10)
                }
                .card()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
            .foregroundStyle(Theme.ink)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                if isDone {
                    Label("You’re signed in", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                        .frame(height: 54)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                } else if failed {
                    // Never a dead end: say what happened, and make going on without an account the main action.
                    VStack(spacing: 6) {
                        Text("Sign in with Apple isn’t available right now. Every feature works without an account, and you can sign in later from the You tab.")
                            .font(.footnote)
                            .foregroundStyle(Theme.inkSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if let code = model.account.lastFailureCode {
                            Text("Error code: \(String(code))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Theme.inkSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    Button(action: onDone) {
                        Text("Continue without an account")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 54)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.roundedRectangle(radius: Theme.radius))
                    .accessibilityIdentifier("signin.continue")
                    signInButton
                        .frame(height: 48)
                } else {
                    signInButton
                        .frame(height: 54)
                    Button("Continue without an account", action: onDone)
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("signin.skip")
                }
            }
            .padding(Theme.spacing)
            .animation(reduceMotion ? nil : Motion.bouncy, value: isDone)
            .animation(reduceMotion ? nil : Motion.gentle, value: failed)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: risen)
        .sensoryFeedback(.success, trigger: isDone)
        .task { await play() }
    }

    private var signInButton: some View {
        SignInWithAppleButton(.signIn) { request in
            AccountService.configure(request)
        } onCompletion: { result in
            finish(result)
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .clipShape(.rect(cornerRadius: Theme.radius, style: .continuous))
        .accessibilityIdentifier("signin.apple")
    }

    // MARK: Scene

    private var scene: some View {
        ZStack {
            // The cloud the summaries rise into.
            Image(systemName: isDone ? "checkmark.icloud.fill" : "icloud.fill")
                .font(.system(size: 76))
                .foregroundStyle(Theme.accentFill)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: cloudPulse)
                .offset(y: -44)
            ForEach(0..<Self.cards, id: \.self) { index in
                card(index)
            }
        }
        .frame(height: 190)
        .accessibilityHidden(true)
    }

    private func card(_ index: Int) -> some View {
        let isUp = index < risen
        let x = CGFloat(index - 1) * 58
        return RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Theme.surface)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(Theme.accentFill).frame(width: 22, height: 4)
                    Capsule().fill(Theme.line).frame(width: 34, height: 3)
                    Capsule().fill(Theme.line).frame(width: 28, height: 3)
                }
                .padding(10)
            }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: Theme.accentFill.opacity(0.16), radius: 8, y: 4)
            .frame(width: 52, height: 64)
            .rotationEffect(.degrees(Double(index - 1) * 6))
            .scaleEffect(isUp ? 0.35 : 1)
            .offset(x: isUp ? 0 : x, y: isUp ? -52 : 62)
            .opacity(isUp ? 0 : 1)
            .animation(.spring(response: 0.6, dampingFraction: 0.78), value: isUp)
    }

    private func benefit(_ symbol: String, _ title: LocalizedStringKey, order: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.headline)
                .foregroundStyle(Theme.accent)
                .frame(width: 34, height: 34)
                .background(Theme.accentSoft, in: .rect(cornerRadius: 12, style: .continuous))
            Text(title)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .entrance(order)
    }

    // MARK: Actions

    private func finish(_ result: Result<ASAuthorization, Error>) {
        switch model.account.complete(result) {
        case .signedIn:
            failed = false
            model.sync.request()
            isDone = true
            cloudPulse += 1
            Task {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 900))
                onDone()
            }
        case .cancelled:
            break
        case .failed:
            failed = true
        }
    }

    private func play() async {
        guard !reduceMotion else {
            risen = Self.cards
            return
        }
        do {
            try await Task.sleep(for: .milliseconds(700))
            for _ in 0..<Self.cards {
                risen += 1
                try await Task.sleep(for: .milliseconds(260))
            }
            cloudPulse += 1
        } catch {
            // The page went away.
        }
    }
}
