import Core
import SwiftUI

struct YouTubeInputView: View {
    let onSubmit: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var isAvailable = true
    @State private var rejections = 0

    private var isValid: Bool {
        if case .youtube = LinkParser.parse(link) { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "captions.bubble.fill")
                        .font(.largeTitle)
                        .foregroundStyle(Theme.accent)
                        .symbolEffect(.bounce, value: isValid)
                        .entrance(0)
                        .accessibilityHidden(true)
                    Text("We read the video’s public captions as text, then summarize them.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .entrance(1)
                    if isAvailable {
                        TextField("YouTube link", text: $link)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .padding(Theme.spacing)
                            .raised()
                            .shake(trigger: rejections)
                            .entrance(2)
                        PasteButton(payloadType: String.self) { @Sendable strings in
                            Task { @MainActor in link = strings.first ?? "" }
                        }
                        .buttonBorderShape(.capsule)
                        .tint(Theme.accentFill)
                        .entrance(3)
                        Button("Summarize") {
                            if isValid { onSubmit(link) } else { rejections += 1 }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(link.isEmpty)
                        .entrance(4)
                    } else {
                        Text(verbatim: AppError.youtubeUnavailable.message).font(.headline).card()
                    }
                }
                .padding(Theme.spacing)
            }
            .pageBackground()
            .navigationTitle("YouTube")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task { isAvailable = await YouTubeReader.isEnabled() }
    }
}
