import Core
import SwiftUI
import UIKit

struct ShareCardSheet: View {
    let summary: Summary
    let onShare: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var theme: ShareCardTheme = .blue
    @State private var tilt: CGSize = .zero
    @State private var sharing: ShareImage?

    private struct ShareImage: Identifiable {
        let id = UUID()
        let image: UIImage
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                ScrollView {
                    ShareCardView(result: summary.result, title: summary.title, language: summary.languageCode, theme: theme)
                        .clipShape(.rect(cornerRadius: 26))
                        .shadow(color: .black.opacity(0.25), radius: 18, x: -tilt.width / 14, y: 10 - tilt.height / 14)
                        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(tilt.width / 16)), axis: (0, 1, 0), perspective: 0.5)
                        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(-tilt.height / 16)), axis: (1, 0, 0), perspective: 0.5)
                        .id(theme)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.9).combined(with: .opacity))
                        .gesture(DragGesture()
                            .onChanged { value in
                                tilt = CGSize(width: max(-140, min(140, value.translation.width)),
                                              height: max(-140, min(140, value.translation.height)))
                            }
                            .onEnded { _ in withAnimation(Motion.playful) { tilt = .zero } })
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                }
                .animation(Motion.bouncy, value: theme)
                ChipBar(values: ShareCardTheme.allCases, selection: theme, title: \.titleKey) { theme = $0 }
                Button("Share image", systemImage: "square.and.arrow.up") {
                    if let image = ShareCardRenderer.image(result: summary.result, title: summary.title,
                                                           language: summary.languageCode, theme: theme) {
                        sharing = ShareImage(image: image)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Theme.spacing)
            }
            .padding(.bottom, Theme.spacing)
            .pageBackground()
            .navigationTitle("Share Card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .sheet(item: $sharing) { item in
            ActivityView(items: [item.image]) { completed in
                if completed { onShare() }
            }
            .presentationDetents([.medium, .large])
        }
    }
}
