import ScamKit
import SwiftUI
import UniformTypeIdentifiers

/// Checks a message or screenshot from the share sheet, without leaving the conversation it came from.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let providers = (extensionContext?.inputItems as? [NSExtensionItem])?.flatMap { $0.attachments ?? [] } ?? []
        let host = UIHostingController(rootView: ShareView(
            load: { await SharedContent.text(from: providers) },
            onClose: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }
        ))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}

private enum SharedContent {
    /// Everything that was shared, because the link often comes apart from the words around it.
    @MainActor static func text(from providers: [NSItemProvider]) async -> String {
        var parts: [String] = []
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                if let image = await data(from: provider), let text = try? await ScreenshotReader.text(in: image) { parts.append(text) }
            } else if provider.canLoadObject(ofClass: URL.self) {
                if let url = await object(URL.self, from: provider) { parts.append(url.absoluteString) }
            } else if provider.canLoadObject(ofClass: String.self) {
                if let text = await object(String.self, from: provider) { parts.append(text) }
            }
        }
        return parts.joined(separator: "\n")
    }

    @MainActor private static func data(from provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(for: .image) { data, _ in continuation.resume(returning: data) }
        }
    }

    @MainActor private static func object<T: _ObjectiveCBridgeable & Sendable>(_ type: T.Type, from provider: NSItemProvider) async -> T?
    where T._ObjectiveCType: NSItemProviderReading {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: type) { value, _ in continuation.resume(returning: value) }
        }
    }
}

private struct ShareView: View {
    let load: () async -> String
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = CheckPhase.looking(at: nil)

    var body: some View {
        NavigationStack {
            CheckScreen(phase: phase) { EmptyView() }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("關閉", systemImage: "xmark", action: onClose) } }
        }
        .task {
            let text = await load()
            guard !text.isEmpty else {
                return withAnimation(.snappy) { phase = .asking("這裡看不到字", detail: "換一張截圖試試。") }
            }
            let message = await AppGroup.check(text)
            withAnimation(.snappy) { phase = .looking(at: message) }
            if !reduceMotion { try? await Task.sleep(for: .seconds(0.75)) }
            withAnimation(.snappy) { phase = .answered(message) }
        }
    }
}
