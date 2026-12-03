import Core
import StoreKit
import SwiftData
import SwiftUI

/// The profile page: what the app has done for you, then every preference.
struct YouView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var paywall: PaywallReason?
    @State private var isManaging = false
    @State private var restoreMessage: String?
    @State private var isRestoring = false
    @State private var isSampling = MockEngine.isPreviewSample
    @State private var seeded = 0
    @State private var testCredits = 0

    private var storeURL: URL? { URL(string: "https://apps.apple.com/app/id\(AppConfig.appStoreID)") }

    var body: some View {
        @Bindable var settings = model.settings
        NavigationStack {
            Form {
                Section {
                    ProfileCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if model.purchases.canPreview { previewTools }

                Section {
                    if model.isUnlimited {
                        Label("Your subscription is active, so summaries don’t use credits.", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Theme.accent)
                        Button("Manage subscription") { isManaging = true }
                    } else {
                        LabeledContent("Credits") {
                            Text(model.balance, format: .number)
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(model.balance)))
                        }
                        Button {
                            paywall = .topUp
                        } label: {
                            Label("Add credits", systemImage: "plus.circle.fill").font(.headline)
                        }
                        .accessibilityIdentifier("you.addCredits")
                    }
                    Button("Restore an earlier subscription") { restore() }
                        .disabled(isRestoring)
                    if let restoreMessage { Text(verbatim: restoreMessage).font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("Credits")
                } footer: {
                    Text("One credit is one summary. Questions, flashcards and exports are included. Credits never expire and are kept on this iPhone.")
                }
                .listRowBackground(Theme.surface)

                Section("Defaults") {
                    Picker("Mode", selection: $settings.defaultMode) {
                        ForEach(SummaryMode.allCases) { Label(LocalizedStringKey($0.titleKey), systemImage: $0.symbol).tag($0) }
                    }
                    Picker("Length", selection: $settings.defaultLength) {
                        ForEach(SummaryLength.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                    }
                    Picker("Summary language", selection: $settings.outputLanguage) {
                        Text("Auto").tag(OutputLanguages.auto)
                        ForEach(OutputLanguages.supported, id: \.self) { Text(verbatim: LanguageNames.native($0)).tag($0) }
                    }
                    Picker("Spoken language", selection: $settings.spokenLanguage) {
                        ForEach(OutputLanguages.supported, id: \.self) { Text(verbatim: LanguageNames.native($0)).tag($0) }
                    }
                }
                .listRowBackground(Theme.surface)

                Section {
                    Picker("AI engine", selection: $settings.enginePreference) {
                        Text("Auto").tag(EnginePreference.auto)
                        Text("On-device only").tag(EnginePreference.onDeviceOnly)
                        Text("Cloud").tag(EnginePreference.cloudOnly)
                    }
                    Toggle("Allow cloud processing", isOn: $settings.hasCloudConsent)
                } header: {
                    Text("Privacy")
                } footer: {
                    Text("To summarize this, the text will be sent to our secure server and processed by Google Gemini. We don’t store it, and it isn’t used to train models. Google may keep it for a limited time to detect abuse.")
                }
                .listRowBackground(Theme.surface)

                Section {
                    if let privacy = AppConfig.privacyURL { Link("Privacy Policy", destination: privacy) }
                    Link("Terms of Use", destination: AppConfig.termsURL)
                    if let email = AppConfig.supportEmail, let url = URL(string: "mailto:\(email)") {
                        Link("Contact support", destination: url)
                    }
                    Button("Rate JustSummarize") {
                        if let url = storeURL.flatMap({ URL(string: $0.absoluteString + "?action=write-review") }) { openURL(url) }
                    }
                    if let storeURL { ShareLink("Share the app", item: storeURL) }
                    LabeledContent("Version", value: AppConfig.appVersion)
                } header: {
                    Text("About")
                } footer: {
                    LogoLockup(size: 34)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 18)
                }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden)
            .dockClearance()
            .pageBackground()
            .navigationTitle("You")
            .manageSubscriptionsSheet(isPresented: $isManaging)
            .paywallSheet($paywall)
            .sensoryFeedback(.selection, trigger: settings.enginePreference)
        }
    }

    /// Present only in preview builds, so the whole app can be tried before launch.
    private var previewTools: some View {
        Section {
            Button("Add 50 test credits") {
                model.purchases.setPreviewBalance(model.balance + 50)
                testCredits += 1
            }
            .sensoryFeedback(.success, trigger: testCredits)
            Button("Use up all credits") { model.purchases.setPreviewBalance(0) }
            Toggle("Sample engine (not real AI)", isOn: $isSampling)
                .onChange(of: isSampling) { _, value in
                    SharedContainer.defaults.set(value, forKey: MockEngine.previewKey)
                }
            Button("Add sample summaries") {
                model.addSampleSummaries(context: context)
                seeded += 1
            }
            .sensoryFeedback(.success, trigger: seeded)
            Button("Show the welcome tour again") {
                model.settings.hasOnboarded = false
            }
        } header: {
            Text("Preview tools")
        } footer: {
            Text("Only in preview builds. Nothing is charged, and test credits never reach customers.")
        }
        .listRowBackground(Theme.goldSoft)
    }

    private func restore() {
        isRestoring = true
        Task {
            defer { isRestoring = false }
            do {
                let restored = try await model.purchases.restore()
                restoreMessage = localized(restored ? "Subscription restored." : "No earlier subscription was found.")
            } catch {
                restoreMessage = error.localizedDescription
            }
        }
    }
}

/// Your face in the app is its logo. It writes itself on each visit while the totals count up.
private struct ProfileCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.entranceToken) private var token
    @State private var total = 0
    @State private var favorites = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                WritingLogo(size: 68, outline: .circle)
                VStack(alignment: .leading, spacing: 6) {
                    Text("You")
                        .font(.title2.weight(.heavy))
                    Group {
                        if model.isUnlimited {
                            Text("Unlimited")
                        } else {
                            Text("Credits: \(model.balance)")
                                .monospacedDigit()
                                .contentTransition(.numericText(value: Double(model.balance)))
                        }
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(model.isUnlimited ? Theme.navy : Theme.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(model.isUnlimited ? Theme.goldFill : Color.white.opacity(0.18), in: .capsule)
                }
            }
            HStack(alignment: .top, spacing: 8) {
                stat("Summaries", value: Text(total, format: .number), number: Double(total), order: 1)
                stat("Time saved", value: Text(verbatim: TimeText.long(minutes: model.settings.savedSeconds / 60)),
                     number: model.settings.savedSeconds, order: 2)
                stat("Favorites", value: Text(favorites, format: .number), number: Double(favorites), order: 3)
            }
        }
        .heroSurface()
        .padding(.bottom, 6)
        .onAppear { recount() }
        .onChange(of: token) { _, _ in recount() }
        .onChange(of: model.usageRevision) { _, _ in recount() }
    }

    private func stat(_ title: LocalizedStringKey, value: Text, number: Double, order: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            value
                .font(.title3.weight(.heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: number))
            Text(title)
                .font(.caption.weight(.semibold))
                .opacity(0.92)
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.white.opacity(0.14), in: .rect(cornerRadius: 18, style: .continuous))
        .entrance(order)
        .accessibilityElement(children: .combine)
    }

    private func recount() {
        withAnimation(Motion.bouncy) {
            total = (try? context.fetchCount(FetchDescriptor<Summary>())) ?? 0
            favorites = (try? context.fetchCount(FetchDescriptor<Summary>(predicate: #Predicate<Summary> { $0.isFavorite }))) ?? 0
        }
    }
}
