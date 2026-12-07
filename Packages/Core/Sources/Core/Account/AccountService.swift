import AuthenticationServices
import CoreLogic
import Foundation
import Observation
import OSLog
import UIKit

/// Who is signed in with Apple, and the picture shown for them.
/// Apple never shares a profile photo, so the picture is one the person chooses.
@MainActor
@Observable
public final class AccountService {
    public static let shared = AccountService()

    public enum Outcome: Sendable {
        case signedIn, cancelled, failed
    }

    private enum Key {
        static let userID = "account.userID"
        static let name = "account.name"
        static let email = "account.email"
        static let updatedAt = "account.profileUpdatedAt"
    }

    public private(set) var userID: String?
    public private(set) var displayName: String?
    public private(set) var email: String?
    public private(set) var avatar: UIImage?
    public private(set) var avatarData: Data?
    public private(set) var profileUpdatedAt = Date(timeIntervalSince1970: 0)
    /// The code of the last failed sign-in (ASAuthorizationError or NSError), shown small so a report can quote it.
    public private(set) var lastFailureCode: Int?

    @ObservationIgnored private let log = Logger(subsystem: "com.vibecode.gistaudio.ancrms", category: "account")

    @ObservationIgnored private let defaults = SharedContainer.defaults

    public var isSignedIn: Bool { userID != nil }

    /// One or two letters for the picture, when there is no photo.
    public var initials: String? {
        guard let displayName else { return nil }
        let letters = displayName.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? nil : String(letters).uppercased()
    }

    private init() {
        userID = defaults.string(forKey: Key.userID)
        displayName = defaults.string(forKey: Key.name)
        email = defaults.string(forKey: Key.email)
        if let stamp = defaults.object(forKey: Key.updatedAt) as? Double { profileUpdatedAt = Date(timeIntervalSince1970: stamp) }
        if userID != nil, let data = try? Data(contentsOf: Self.avatarURL) {
            avatarData = data
            avatar = UIImage(data: data)
        }
    }

    // MARK: Signing in and out

    /// Sets the button's request: name and email are only provided the first time.
    public static func configure(_ request: ASAuthorizationAppleIDRequest) {
        request.requestedScopes = [.fullName, .email]
    }

    @discardableResult
    public func complete(_ result: Result<ASAuthorization, Error>) -> Outcome {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return .cancelled }
            let ns = error as NSError
            lastFailureCode = ns.code
            log.error("Sign in with Apple failed: \(ns.domain, privacy: .public) \(ns.code, privacy: .public)")
            return .failed
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                lastFailureCode = -1
                return .failed
            }
            lastFailureCode = nil
            if let current = userID, current != credential.user { clearProfile() }
            userID = credential.user
            defaults.set(credential.user, forKey: Key.userID)
            if let components = credential.fullName {
                let name = PersonNameComponentsFormatter().string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { displayName = name; defaults.set(name, forKey: Key.name) }
            }
            if let mail = credential.email { email = mail; defaults.set(mail, forKey: Key.email) }
            touch()
            return .signedIn
        }
    }

    /// Signing out keeps every summary on this iPhone. It only stops syncing.
    public func signOut() {
        userID = nil
        defaults.removeObject(forKey: Key.userID)
        clearProfile()
    }

    /// Signs out if the person stopped using Sign in with Apple for this app in Settings.
    public func checkCredential() async {
        guard let userID else { return }
        guard let state = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: userID) else { return }
        if state == .revoked || state == .notFound { signOut() }
    }

    // MARK: Profile

    /// What is synced between devices. Nil when there is nothing to share yet.
    public var profile: SyncProfile? {
        guard isSignedIn, displayName != nil || avatarData != nil else { return nil }
        return SyncProfile(name: displayName, avatarJPEG: avatarData, updatedAt: SyncCodec.stamp(profileUpdatedAt))
    }

    public func apply(_ profile: SyncProfile) {
        guard isSignedIn else { return }
        if let name = profile.name, displayName == nil || profile.updatedAt > profileUpdatedAt {
            displayName = name
            defaults.set(name, forKey: Key.name)
        }
        setAvatarData(profile.avatarJPEG)
        profileUpdatedAt = profile.updatedAt
        defaults.set(profile.updatedAt.timeIntervalSince1970, forKey: Key.updatedAt)
    }

    /// Crops the chosen photo to a square and keeps a small copy.
    public func setAvatar(imageData: Data) {
        guard isSignedIn, let image = UIImage(data: imageData) else { return }
        let side: CGFloat = 320
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let shortest = min(image.size.width, image.size.height)
        guard shortest > 0 else { return }
        let scale = side / shortest
        let drawn = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).jpegData(withCompressionQuality: 0.82) { _ in
            image.draw(in: CGRect(x: (side - drawn.width) / 2, y: (side - drawn.height) / 2, width: drawn.width, height: drawn.height))
        }
        setAvatarData(jpeg)
        touch()
    }

    public func removeAvatar() {
        setAvatarData(nil)
        touch()
    }

    private func setAvatarData(_ data: Data?) {
        avatarData = data
        avatar = data.flatMap { UIImage(data: $0) }
        if let data {
            try? FileManager.default.createDirectory(at: Self.avatarURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: Self.avatarURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: Self.avatarURL)
        }
    }

    private func touch() {
        profileUpdatedAt = SyncCodec.stamp(Date())
        defaults.set(profileUpdatedAt.timeIntervalSince1970, forKey: Key.updatedAt)
    }

    private func clearProfile() {
        displayName = nil
        email = nil
        profileUpdatedAt = Date(timeIntervalSince1970: 0)
        setAvatarData(nil)
        for key in [Key.name, Key.email, Key.updatedAt] { defaults.removeObject(forKey: key) }
    }

    private static var avatarURL: URL {
        URL.applicationSupportDirectory.appendingPathComponent("account-avatar.jpg")
    }
}
