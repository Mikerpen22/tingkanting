import SwiftUI
import UniformTypeIdentifiers

/// The system's paste control, stretched to a size that's easy to hit. Any other paste button makes iOS ask
/// for permission each time, and SwiftUI's own can't grow.
struct PasteControl: UIViewRepresentable {
    let onPaste: (String) -> Void

    func makeCoordinator() -> Target { Target() }

    func makeUIView(context: Context) -> UIPasteControl {
        let configuration = UIPasteControl.Configuration()
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = UIColor(resource: context.environment.paint.action)
        configuration.baseForegroundColor = UIColor(resource: .onFill)
        let control = UIPasteControl(configuration: configuration)
        control.target = context.coordinator
        return control
    }

    func updateUIView(_ control: UIPasteControl, context: Context) { context.coordinator.onPaste = onPaste }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIPasteControl, context: Context) -> CGSize? {
        // iOS blanks and disables the control if its label doesn't fit, so it has to grow with the text size.
        CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: max(76, uiView.intrinsicContentSize.height))
    }

    final class Target: UIView {
        var onPaste: (String) -> Void = { _ in }

        init() {
            super.init(frame: .zero)
            pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.text.identifier, UTType.url.identifier])
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

        override func paste(itemProviders: [NSItemProvider]) {
            guard let provider = itemProviders.first(where: { $0.canLoadObject(ofClass: String.self) }) else { return }
            _ = provider.loadObject(ofClass: String.self) { [weak self] text, _ in
                guard let text else { return }
                Task { @MainActor in self?.onPaste(text) }
            }
        }
    }
}
