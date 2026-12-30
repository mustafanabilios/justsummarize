import Core
import SwiftUI

/// One version's page of What's New.
struct WhatsNewPage: Identifiable {
    let version: String
    let notes: [ReleaseNote]
    var id: String { version }
}

/// Shown once after an update: what changed in this version, the big things first and the
/// small fixes folded into one closing line.
struct WhatsNewView: View {
    let version: String
    let notes: [ReleaseNote]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header.entrance(0)
                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                            WhatsNewRow(note: note).entrance(index + 1)
                        }
                    }
                    .padding(.horizontal, 26)
                }
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)

            Button {
                dismiss()
            } label: {
                Text("Continue")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 24)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .accessibilityIdentifier("whatsnew.continue")
        }
        .pageBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("whatsnew.sheet")
    }

    /// The same blue as the Home hero, so the sheet reads as part of the app.
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Version \(version)")
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Theme.goldFill, in: .capsule)
            Text("What’s New")
                .font(.largeTitle.weight(.heavy))
                .foregroundStyle(Theme.onAccent)
                .accessibilityAddTraits(.isHeader)
            Text("Here’s what changed since you last opened JustSummarize.")
                .font(.subheadline)
                .foregroundStyle(Theme.onAccent.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 26)
        .padding(.top, 44)
        .padding(.bottom, 30)
        .background(Theme.hero)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Theme.radius + 8, bottomTrailingRadius: Theme.radius + 8))
    }
}

private struct WhatsNewRow: View {
    let note: ReleaseNote

    private var isPolish: Bool { note == .polish }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: note.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isPolish ? Theme.gold : Theme.accent)
                .frame(width: 48, height: 48)
                .background(isPolish ? Theme.goldSoft : Theme.accentSoft, in: .rect(cornerRadius: 14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(LocalizedStringKey(note.titleKey))
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                if let body = note.bodyKey {
                    Text(LocalizedStringKey(body))
                        .font(.subheadline)
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
