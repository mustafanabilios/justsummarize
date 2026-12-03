import SwiftUI

/// The person's picture: their chosen photo, their initials once signed in, otherwise the app's logo.
public struct AvatarView: View {
    private let size: CGFloat
    private var account = AccountService.shared

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let image = account.avatar {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(.circle)
                    .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: max(1, size / 34)))
            } else if let initials = account.initials {
                Text(verbatim: initials)
                    .font(.system(size: size * 0.4, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: size, height: size)
                    .background(Theme.accentFill, in: .circle)
                    .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: max(1, size / 34)))
            } else {
                LogoTile(size: size, outline: .circle)
            }
        }
        .accessibilityHidden(true)
    }
}
