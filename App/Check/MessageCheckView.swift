import PhotosUI
import ScamKit
import SwiftUI

/// Takes a message by paste, screenshot or typing, or starts with one Siri already heard.
struct MessageCheckView: View {
    private let given: String?
    private let onAlreadyPaid: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CheckPhase
    @State private var typed = ""
    @State private var isWriting = false
    @State private var isPickingPhoto = false
    @State private var photo: PhotosPickerItem?
    @FocusState private var isTyping: Bool

    init(_ given: String?, onAlreadyPaid: @escaping () -> Void) {
        self.given = given
        self.onAlreadyPaid = onAlreadyPaid
        _phase = State(initialValue: given == nil ? .asking("把訊息給我看") : .looking(at: nil))
    }

    var body: some View {
        CheckScreen(phase: phase, typed: typed, onAlreadyPaid: onAlreadyPaid) { input }
            // Above the keyboard, which would otherwise cover it.
            .buttonBar {
                if case .asking = phase, !typed.isEmpty {
                    Button("檢查") { Task { await check(typed) } }
                        .buttonStyle(.bigPrimary)
                }
            }
            .animation(.snappy, value: typed.isEmpty)
            .animation(.snappy, value: isWriting)
            .photosPicker(isPresented: $isPickingPhoto, selection: $photo, matching: .any(of: [.screenshots, .images]))
            // Coming back from the next screen starts the task again.
            .task { if let given, case .looking = phase { await check(given) } }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task { await read(item) }
            }
    }

    @ViewBuilder private var input: some View {
        if case .asking = phase {
            if isWriting {
                TextField("訊息", text: $typed, axis: .vertical)
                    .font(.title3)
                    .lineLimit(4...8)
                    .focused($isTyping)
                    .padding(20)
                    .background(Color(.soft), in: .rect(cornerRadius: 26))
                    .onAppear { isTyping = true }
                    .onChange(of: isTyping) { if !isTyping, typed.isEmpty { isWriting = false } }
            } else {
                VStack(spacing: 12) {
                    PasteControl { text in Task { await check(text) } }
                    TileGrid(columns: 2) {
                        Button { isPickingPhoto = true } label: { Tile(short: "截圖") { Symbol("photo.fill") } }
                        Button { isWriting = true } label: { Tile(short: "自己打") { Symbol("keyboard.fill") } }
                    }
                    .buttonStyle(TileButtonStyle())
                }
            }
        }
    }

    private func read(_ item: PhotosPickerItem) async {
        withAnimation(.snappy) { phase = .looking(at: nil) }
        photo = nil
        let text = await item.recognizedText()
        guard !text.isEmpty else {
            return withAnimation(.snappy) { phase = .asking("這張圖看不到字", detail: "換一張，或貼上文字。") }
        }
        await check(text)
    }

    private func check(_ text: String) async {
        isTyping = false
        let message = await AppGroup.check(text)
        withAnimation(.snappy) { phase = .looking(at: message) }
        // Time to see the message land and the eyes run along it. Without it the answer seems to come from nowhere.
        if !reduceMotion { try? await Task.sleep(for: .seconds(0.75)) }
        withAnimation(.snappy) { phase = .answered(message) }
    }
}

extension PhotosPickerItem {
    /// Empty when the photo can't be loaded or holds no text. Either way the person needs another picture.
    fileprivate func recognizedText() async -> String {
        guard let data = try? await loadTransferable(type: Data.self) else { return "" }
        return (try? await ScreenshotReader.text(in: data)) ?? ""
    }
}
