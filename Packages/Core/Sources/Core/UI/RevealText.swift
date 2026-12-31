import SwiftUI

/// Draws text in with a rising, sharpening wave. Right-to-left text is revealed line by
/// line so connected scripts are never revealed backwards.
private struct RevealRenderer: TextRenderer {
    var progress: Double
    var byLine: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        if byLine {
            let lines = Array(layout)
            for (index, line) in lines.enumerated() {
                let local = amount(index, of: lines.count, window: 1.6)
                var copy = context
                copy.opacity = local
                copy.translateBy(x: 0, y: (1 - local) * 10)
                copy.draw(line)
            }
        } else {
            let slices = layout.flatMap { line in line.flatMap { run in Array(run) } }
            let amounts = slices.indices.map { amount($0, of: slices.count, window: 10) }
            // Letters still to come are not drawn at all, and those on their way in share two blurs.
            // A filter per letter meant a hundred of them in every frame, enough to stall a page.
            for (range, radius) in [(0.0..<0.5, 3.0), (0.5..<1.0, 1.0)] {
                let arriving = slices.indices.filter { amounts[$0] > 0 && range.contains(amounts[$0]) }
                guard !arriving.isEmpty else { continue }
                var soft = context
                soft.addFilter(.blur(radius: radius))
                soft.drawLayer { layer in
                    for index in arriving { draw(slices[index], amount: amounts[index], in: layer) }
                }
            }
            for index in slices.indices where amounts[index] >= 1 { context.draw(slices[index]) }
        }
    }

    private func draw(_ slice: Text.Layout.RunSlice, amount: Double, in context: GraphicsContext) {
        var copy = context
        copy.opacity = amount
        copy.translateBy(x: 0, y: (1 - amount) * 8)
        copy.draw(slice)
    }

    private func amount(_ index: Int, of count: Int, window: Double) -> Double {
        let head = progress * (Double(count) + window)
        return min(1, max(0, (head - Double(index)) / window))
    }
}

public struct RevealText: View {
    private let text: String
    private let delay: Double
    @State private var progress: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    public init(_ text: String, delay: Double = 0) {
        self.text = text
        self.delay = delay
    }

    public var body: some View {
        Text(verbatim: text)
            .textRenderer(RevealRenderer(progress: reduceMotion ? 1 : progress, byLine: layoutDirection == .rightToLeft))
            .onAppear {
                guard !reduceMotion else { return }
                let duration = min(1.5, 0.45 + Double(text.count) * 0.012)
                withAnimation(.easeOut(duration: duration).delay(delay)) { progress = 1 }
            }
    }
}
