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
                if let image = await load(.image, from: provider, as: picture), let text = try? await ScreenshotReader.text(in: image) { parts.append(text) }
            } else if let type = [UTType.url, .plainText].first(where: { provider.hasItemConformingToTypeIdentifier($0.identifier) }) {
                if let text = await load(type, from: provider, as: words) { parts.append(text) }
            }
        }
        return parts.joined(separator: "\n")
    }

    /// `loadObject` is newer, but it fails on text from many apps, which arrives as an archived object.
    @MainActor private static func load<T: Sendable>(_ type: UTType, from provider: NSItemProvider, as read: @escaping @Sendable (NSSecureCoding?) -> T?) async -> T? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type.identifier) { item, _ in continuation.resume(returning: read(item)) }
        }
    }

    @Sendable private static func words(_ item: NSSecureCoding?) -> String? {
        item as? String ?? (item as? URL)?.absoluteString ?? (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Photos hands over a file, and the screenshot editor the picture itself. A web address would be fetched, so it's left alone.
    @Sendable private static func picture(_ item: NSSecureCoding?) -> Data? {
        item as? Data ?? (item as? URL).flatMap { $0.isFileURL ? try? Data(contentsOf: $0) : nil } ?? (item as? UIImage)?.pngData()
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
                .chosenPaint()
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
