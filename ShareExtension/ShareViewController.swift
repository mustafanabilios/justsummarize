import Core
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.applyNavigationAppearance()
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        let root = ShareRootView(loader: SharedItemLoader(providers: providers)) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
        .tint(Theme.accent)
        .fontDesign(.rounded)
        .modelContainer(Persistence.shared)

        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        host.didMove(toParent: self)
    }
}

/// Turns whatever was shared into a job input. Preference: PDF, images, web link, text.
@MainActor
struct SharedItemLoader {
    let providers: [NSItemProvider]

    func load() async -> JobInput? {
        if let provider = first(.pdf), let data = await data(provider, .pdf) {
            return .pdf(data: data, name: provider.suggestedName ?? "PDF")
        }
        let imageProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
        if !imageProviders.isEmpty {
            var images: [Data] = []
            for provider in imageProviders.prefix(5) {
                if let data = await data(provider, .image) { images.append(data) }
            }
            if !images.isEmpty { return .images(images) }
        }
        if let provider = first(.url), let url = await url(provider), !url.isFileURL {
            return .raw(url.absoluteString)
        }
        if let provider = first(.plainText), let data = await data(provider, .plainText) {
            return .raw(String(decoding: data, as: UTF8.self))
        }
        return nil
    }

    private func first(_ type: UTType) -> NSItemProvider? {
        providers.first { $0.hasItemConformingToTypeIdentifier(type.identifier) }
    }

    private func data(_ provider: NSItemProvider, _ type: UTType) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(for: type) { @Sendable data, _ in
                continuation.resume(returning: data)
            }
        }
    }

    private func url(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in
                continuation.resume(returning: url)
            }
        }
    }
}
