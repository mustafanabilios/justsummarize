import SwiftUI

/// The motion system. Every animation is finite and triggered by a state change, so
/// nothing renders while the screen is at rest. Patterns follow the Motionary
/// dictionary (MIT); see THIRD_PARTY_NOTICES.md.
public enum Motion {
    public static let snappy = Animation.snappy(duration: 0.32, extraBounce: 0.04)
    public static let bouncy = Animation.spring(response: 0.46, dampingFraction: 0.72)
    public static let playful = Animation.spring(response: 0.5, dampingFraction: 0.6)
    public static let gentle = Animation.smooth(duration: 0.5)
    /// The liquid stretch of glass changing shape.
    public static let morph = Animation.spring(response: 0.46, dampingFraction: 0.76)

    public static func stagger(_ index: Int, base: Animation = bouncy) -> Animation {
        base.delay(Double(min(index, 12)) * 0.055)
    }
}

extension EnvironmentValues {
    /// Changes each time a page is revisited, so its entrance plays again.
    @Entry public var entranceToken: Int = 0
}

/// Staggered entrance: rise, sharpen and settle.
private struct Entrance: ViewModifier {
    let order: Int
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.entranceToken) private var token

    func body(content: Content) -> some View {
        let visible = isShown || reduceMotion
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 22)
            .scaleEffect(visible ? 1 : 0.96)
            .blur(radius: visible ? 0 : 6)
            .animation(reduceMotion || !isShown ? nil : Motion.stagger(order), value: isShown)
            .onAppear { isShown = true }
            .onChange(of: token) { _, _ in replay() }
    }

    private func replay() {
        guard !reduceMotion else { return }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { isShown = false }
        Task {
            // One frame, so the reset is drawn before the entrance starts again.
            try? await Task.sleep(for: .milliseconds(20))
            isShown = true
        }
    }
}

/// Cards soften as they leave the viewport.
private struct ScrollDepth: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion
        content.scrollTransition(.interactive) { effect, phase in
            effect
                .opacity(still || phase.isIdentity ? 1 : 0.55)
                .scaleEffect(still || phase.isIdentity ? 1 : 0.94)
        }
    }
}

/// Springs down under the finger with a soft haptic.
public struct PressableButtonStyle: ButtonStyle {
    private let scale: CGFloat

    public init(scale: CGFloat = 0.95) {
        self.scale = scale
    }

    public func makeBody(configuration: Configuration) -> some View {
        PressableBody(configuration: configuration, scale: scale)
    }

    private struct PressableBody: View {
        let configuration: Configuration
        let scale: CGFloat
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
                .brightness(configuration.isPressed ? -0.03 : 0)
                .animation(.spring(response: 0.26, dampingFraction: 0.58), value: configuration.isPressed)
                .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
        }
    }
}

/// The primary full-width action.
public struct PrimaryButtonStyle: ButtonStyle {
    private let fillsWidth: Bool

    public init(fillsWidth: Bool = true) {
        self.fillsWidth = fillsWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        PrimaryBody(configuration: configuration, fillsWidth: fillsWidth)
    }

    private struct PrimaryBody: View {
        let configuration: Configuration
        let fillsWidth: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            PressableButtonStyle(scale: 0.97).makeBody(configuration: configuration)
                .font(.headline)
                .foregroundStyle(Theme.onAccent)
                .tint(Theme.onAccent)
                .padding(.horizontal, fillsWidth ? 0 : 18)
                .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: fillsWidth ? 56 : 44)
                .background {
                    Capsule()
                        .fill(Theme.hero)
                        .shadow(color: Theme.accentFill.opacity(isEnabled ? 0.32 : 0), radius: 14, y: 8)
                }
                .contentShape(.capsule)
                .opacity(isEnabled ? 1 : 0.45)
        }
    }
}

/// A short horizontal shake, replayed each time `trigger` changes.
private struct Shake: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion
        return content.keyframeAnimator(initialValue: CGFloat.zero, trigger: trigger) { view, x in
            view.offset(x: still ? 0 : x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-12, duration: 0.07)
                LinearKeyframe(10, duration: 0.07)
                LinearKeyframe(-7, duration: 0.07)
                LinearKeyframe(4, duration: 0.07)
                SpringKeyframe(0, duration: 0.2)
            }
        }
    }
}

private struct GlassSurface<S: Shape>: ViewModifier {
    let shape: S
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Theme.surface, in: shape)
        } else {
            content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        }
    }
}

/// A raised surface: white on warm white, with a hairline and a soft shadow.
private struct Raised: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.shadow, radius: 14, y: 7)
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

private struct CardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(Theme.spacing)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Theme.ink)
            .modifier(Raised(radius: Theme.radius))
    }
}

/// The Bright Blue surface with two soft rings of light in its corner.
private struct HeroSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(Theme.onAccent)
            .background {
                let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
                shape
                    .fill(Theme.hero)
                    .overlay(alignment: .topTrailing) {
                        ZStack {
                            Circle().fill(.white.opacity(0.08)).frame(width: 190, height: 190)
                            Circle().fill(.white.opacity(0.08)).frame(width: 108, height: 108)
                        }
                        .offset(x: 62, y: -78)
                    }
                    .clipShape(shape)
                    .shadow(color: Theme.accentFill.opacity(0.3), radius: 20, y: 12)
            }
    }
}

extension View {
    public func entrance(_ order: Int = 0) -> some View { modifier(Entrance(order: order)) }
    public func scrollDepth() -> some View { modifier(ScrollDepth()) }
    public func shake(trigger: Int) -> some View { modifier(Shake(trigger: trigger)) }
    public func card() -> some View { modifier(CardSurface()) }
    public func raised(radius: CGFloat = Theme.radius) -> some View { modifier(Raised(radius: radius)) }
    public func heroSurface() -> some View { modifier(HeroSurface()) }
    /// The warm page behind a whole screen.
    public func pageBackground() -> some View { background(Theme.background.ignoresSafeArea()) }

    public func glassSurface(_ shape: some Shape = RoundedRectangle(cornerRadius: Theme.radius), interactive: Bool = false) -> some View {
        modifier(GlassSurface(shape: shape, interactive: interactive))
    }
}

/// One ring that expands and fades each time `trigger` changes. Invisible at rest.
public struct BurstRing: View {
    private struct Values {
        var scale: CGFloat = 0.4
        var opacity: Double = 0
    }

    private let trigger: Int
    private let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(trigger: Int, color: Color = Theme.goldFill) {
        self.trigger = trigger
        self.color = color
    }

    public var body: some View {
        Circle()
            .stroke(color, lineWidth: 3)
            .keyframeAnimator(initialValue: Values(), trigger: reduceMotion ? 0 : trigger) { view, value in
                view.scaleEffect(value.scale).opacity(value.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0.4, duration: 0.01)
                    CubicKeyframe(2.4, duration: 0.8)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0.9, duration: 0.05)
                    LinearKeyframe(0, duration: 0.76)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A soft colour wash behind hero screens. It drifts once when `step` changes, then rests.
public struct AmbientBackground: View {
    private let step: Int
    @State private var phase: Float = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(step: Int = 0) {
        self.step = step
    }

    /// Only the middle point moves, so one step change is one short interpolation.
    private var points: [SIMD2<Float>] {
        let middle = SIMD2<Float>(0.5 + 0.22 * sin(phase * 1.7), 0.42 + 0.18 * cos(phase * 1.3))
        return [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], middle, [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ]
    }

    private var colors: [Color] {
        [Theme.accentFill.opacity(0.22), Theme.sky.opacity(0.28), Theme.goldFill.opacity(0.22),
         .clear, Theme.accentFill.opacity(0.11), .clear,
         .clear, .clear, .clear]
    }

    public var body: some View {
        ZStack {
            Theme.background
            MeshGradient(width: 3, height: 3, points: points, colors: colors)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear { drift(to: Float(step) + 1) }
        .onChange(of: step) { _, value in drift(to: Float(value) + 1) }
    }

    private func drift(to value: Float) {
        guard !reduceMotion else { return }
        withAnimation(.smooth(duration: 2.2)) { phase = value }
    }
}
