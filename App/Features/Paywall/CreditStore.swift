import Core
import SwiftUI

/// The credit store. The blue field is the purchase made visible: one mark per summary,
/// amber for the credits already owned and white for the pack being chosen.
struct CreditStore: View {
    let reason: PaywallReason
    let onClose: () -> Void

    private enum Stage: Equatable {
        case choosing, buying, added(Int), pending
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pack: CreditPack = .popular
    @State private var stage: Stage = .choosing
    @State private var message: String?
    @State private var failures = 0
    @State private var celebrations = 0
    @Namespace private var selection

    private var purchases: PurchasesService { model.purchases }
    private var owned: Int { purchases.balance }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                field
                packs
            }
            .padding(.horizontal, Theme.spacing)
            .padding(.top, 58)
            .padding(.bottom, 8)
            .foregroundStyle(Theme.ink)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { footer }
        .overlay(alignment: .topTrailing) { closeButton }
        .pageBackground()
        .interactiveDismissDisabled(stage == .buying)
        .sensoryFeedback(.selection, trigger: pack)
        .sensoryFeedback(.success, trigger: celebrations)
        .sensoryFeedback(.error, trigger: failures)
        .task {
            if purchases.products.isEmpty { await purchases.loadProducts() }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(owned == 0 && reason == .outOfCredits ? "You’re out of credits" : "Add credits")
                .font(.largeTitle.weight(.heavy))
                .accessibilityAddTraits(.isHeader)
                .entrance(0)
            Text(owned > 0
                 ? "Credits you have: \(owned). They stay when you add more."
                 : "One credit is one summary of anything: a PDF, a link, a video or a recording.")
                .font(.body)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .entrance(1)
        }
    }

    // MARK: The field

    private var shownTotal: Int {
        if case .added = stage { return owned }
        return owned + pack.credits
    }

    private var field: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(shownTotal, format: .number)
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(shownTotal)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("summaries ready")
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.86)
                }
                Spacer(minLength: 12)
                if let pace = paceText {
                    Text(pace)
                        .font(.footnote.weight(.semibold))
                        .multilineTextAlignment(.trailing)
                        .opacity(0.86)
                        .contentTransition(.interpolate)
                        .frame(maxWidth: 130, alignment: .trailing)
                }
            }
            CreditField(owned: owned, adding: stageAdds ? 0 : pack.credits)
                .frame(height: 132)
            HStack(spacing: 14) {
                legend(Theme.goldFill, owned > 0 ? "Yours: \(owned)" : "Yours: none")
                if !stageAdds { legend(.white, "This pack: \(pack.credits)") }
            }
            .font(.caption.weight(.semibold))
        }
        .heroSurface()
        .overlay { BurstRing(trigger: celebrations, color: .white).frame(width: 160, height: 160) }
        .animation(reduceMotion ? nil : .spring(response: 0.9, dampingFraction: 0.86), value: pack)
        .animation(reduceMotion ? nil : Motion.bouncy, value: stage)
        .accessibilityElement(children: .combine)
        .entrance(2)
    }

    private var stageAdds: Bool {
        if case .added = stage { return true }
        return false
    }

    private var paceText: String? {
        guard let weeks = pack.weeks(atItemsPerWeek: model.settings.itemsPerWeek), !stageAdds else { return nil }
        return weeks == 1 ? localized("About a week at your pace") : String(localized: "About \(weeks) weeks at your pace")
    }

    private func legend(_ color: Color, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            CreditGlyph().fill(color).frame(width: 14, height: 10)
            Text(title).monospacedDigit()
        }
    }

    // MARK: Packs

    private var packs: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(CreditPack.allCases) { value in
                PackTile(pack: value, price: purchases.price(of: value), each: purchases.pricePerCredit(of: value),
                         isSelected: value == pack, selection: selection) {
                    withAnimation(Motion.bouncy) { pack = value }
                }
                .disabled(stage == .buying)
            }
        }
        .padding(.top, 14)
        .entrance(3)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 10) {
            if let message {
                Text(verbatim: message)
                    .font(.footnote)
                    .foregroundStyle(Theme.danger)
                    .multilineTextAlignment(.center)
                    .shake(trigger: failures)
            }
            Button(action: buy) {
                ZStack {
                    switch stage {
                    case .choosing:
                        if let price = purchases.price(of: pack) {
                            Text("Buy \(pack.credits) credits for \(price)")
                        } else {
                            Text("Buy \(pack.credits) credits")
                        }
                    case .buying:
                        ProgressView()
                    case .added(let count):
                        Label("\(count) credits added", systemImage: "checkmark")
                    case .pending:
                        Text("Waiting for approval")
                    }
                }
                .contentTransition(.interpolate)
                .monospacedDigit()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(stage != .choosing || purchases.price(of: pack) == nil)
            .accessibilityIdentifier("store.buy")

            if stage == .pending {
                Text("The credits appear by themselves once the purchase is approved.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
            } else if !purchases.hasPrices {
                if purchases.isLoading {
                    ProgressView()
                } else {
                    Button("Packs couldn’t be loaded. Try again") { Task { await purchases.start() } }
                        .font(.footnote.weight(.semibold))
                        .frame(minHeight: 44)
                }
            } else {
                Text(purchases.canPreview && purchases.products.isEmpty
                     ? "Preview build: buying adds the credits and charges nothing."
                     : "One-time purchase. No subscription. Credits never expire.")
                    .font(.caption)
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 18) {
                Link("Terms of Use", destination: AppConfig.termsURL)
                if let privacy = AppConfig.privacyURL { Link("Privacy Policy", destination: privacy) }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Theme.accent)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, Theme.spacing)
        .padding(.top, 14)
        .background {
            Theme.background
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18)],
                                     startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea(edges: .bottom)
        }
        .animation(Motion.snappy, value: stage)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .glassSurface(Circle(), interactive: true)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.trailing, Theme.spacing)
        .padding(.top, 8)
        .disabled(stage == .buying)
        .accessibilityLabel("Close")
        .accessibilityIdentifier("paywall.close")
    }

    // MARK: Buying

    private func buy() {
        let chosen = pack
        message = nil
        stage = .buying
        Task {
            do {
                switch try await purchases.buy(chosen) {
                case .added(let count):
                    stage = .added(count)
                    celebrations += 1
                    model.refreshUsage()
                    try? await Task.sleep(for: .milliseconds(1300))
                    onClose()
                case .cancelled:
                    stage = .choosing
                case .pending:
                    stage = .pending
                }
            } catch {
                stage = .choosing
                message = (error as? AppError)?.message ?? error.localizedDescription
                failures += 1
            }
        }
    }
}

/// One pack. The popular one carries a tab that is part of its outline.
private struct PackTile: View {
    let pack: CreditPack
    let price: String?
    let each: String?
    let isSelected: Bool
    let selection: Namespace.ID
    let choose: () -> Void

    private var isPopular: Bool { pack == .popular }

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 4) {
                Text(pack.credits, format: .number)
                    .font(.title.weight(.heavy))
                    .monospacedDigit()
                Text("credits")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.inkSecondary)
                Spacer(minLength: 10)
                Text(verbatim: price ?? "–")
                    .font(.headline)
                    .monospacedDigit()
                if let each {
                    Text("\(each) each")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: isPopular ? 156 : 140)
            .foregroundStyle(Theme.ink)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(isSelected ? Theme.accentSoft : Theme.surface)
                    .shadow(color: Theme.shadow, radius: isSelected ? 16 : 10, y: isSelected ? 9 : 5)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Theme.line, lineWidth: 1)
                if isSelected {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Theme.accentFill, lineWidth: 2.5)
                        .matchedGeometryEffect(id: "pack", in: selection)
                }
            }
            .overlay(alignment: .top) {
                if isPopular {
                    Text("Most popular")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(Theme.onAccent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Theme.accentFill, in: .capsule)
                        .offset(y: -11)
                }
            }
            .scaleEffect(isSelected ? 1 : 0.97)
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(PressableButtonStyle(scale: 0.95))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("store.pack.\(pack.credits)")
    }
}

/// Up to 200 marks in a 20 by 10 field. `range` is animatable, so a new pack fills the
/// field mark by mark in one spring instead of switching at once.
private struct CreditMarks: Shape {
    var range: AnimatablePair<Double, Double>
    nonisolated static let columns = 20
    nonisolated static let rows = 10
    nonisolated static var capacity: Int { columns * rows }

    var animatableData: AnimatablePair<Double, Double> {
        get { range }
        set { range = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cellWidth = rect.width / CGFloat(Self.columns)
        let cellHeight = rect.height / CGFloat(Self.rows)
        let lower = max(0, range.first)
        let upper = min(Double(Self.capacity), range.second)
        guard upper > lower else { return path }
        for index in Int(lower)..<Int(upper.rounded(.up)) {
            let fraction = min(1, upper - Double(index))
            guard fraction > 0 else { continue }
            let column = index % Self.columns
            let row = index / Self.columns
            let cell = CGRect(x: CGFloat(column) * cellWidth, y: CGFloat(row) * cellHeight, width: cellWidth, height: cellHeight)
            let glyph = cell.insetBy(dx: cellWidth * 0.16, dy: cellHeight * 0.24)
            let grown = CGRect(x: glyph.minX, y: glyph.minY, width: glyph.width * fraction, height: glyph.height)
            path.addPath(LogoGeometry.glyph(in: grown))
        }
        return path
    }
}

private struct CreditField: View {
    let owned: Int
    let adding: Int

    var body: some View {
        let ownedShown = min(owned, CreditMarks.capacity)
        let total = min(owned + adding, CreditMarks.capacity)
        ZStack {
            CreditMarks(range: AnimatablePair(0, Double(CreditMarks.capacity)))
                .fill(.white.opacity(0.16))
            CreditMarks(range: AnimatablePair(0, Double(ownedShown)))
                .fill(Theme.goldFill)
            CreditMarks(range: AnimatablePair(Double(ownedShown), Double(total)))
                .fill(.white)
        }
        // Fills in the reading direction.
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Presents the credit store whenever `reason` is set.
    func paywallSheet(_ reason: Binding<PaywallReason?>, onDismiss: @escaping () -> Void = {}) -> some View {
        sheet(item: reason, onDismiss: onDismiss) { value in
            CreditStore(reason: value) { reason.wrappedValue = nil }
        }
    }
}
