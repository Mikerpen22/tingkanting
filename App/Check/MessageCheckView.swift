import PhotosUI
import ScamKit
import SwiftUI

/// Takes a message by paste, screenshot or typing, or starts with one Siri already heard.
struct MessageCheckView: View {
    private let given: String?
    private let onAlreadyPaid: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isPrivateCovered) private var isCovered
    @Environment(\.scenePhase) private var scenePhase
    @State private var canPaste = Self.hasText
    @State private var copies = UIPasteboard.general.changeCount
    @State private var asksHow = false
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
        CheckScreen(phase: phase, typed: typed, showsHand: !isShowingHow, onAlreadyPaid: onAlreadyPaid) { input }
            // Above the keyboard, which would otherwise cover it.
            .buttonBar {
                if case .asking = phase, !typed.isEmpty {
                    Button("檢查") { Task { await check(typed) } }
                        .buttonStyle(.bigPrimary)
                }
            }
            .animation(.snappy, value: typed.isEmpty)
            .animation(.snappy, value: isWriting)
            .animation(.snappy, value: isShowingHow)
            // Back from copying it. Someone who only went to look again keeps the demo.
            .onChange(of: scenePhase) {
                guard copies != UIPasteboard.general.changeCount else { return }
                (copies, canPaste, asksHow) = (UIPasteboard.general.changeCount, Self.hasText, false)
            }
            .photosPicker(isPresented: $isPickingPhoto, selection: $photo, matching: .any(of: [.screenshots, .images]))
            // Coming back from the next screen starts the task again.
            .task { if let given, case .looking = phase { await check(given) } }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                Task { await read(item) }
            }
    }

    /// This only asks whether there's text. It doesn't read it, so iOS has nothing to ask the person.
    private static var hasText: Bool { UIPasteboard.general.hasStrings || UIPasteboard.general.hasURLs }

    /// With nothing to paste, the paste button would be dead. How to copy goes there instead.
    private var isShowingHow: Bool { if case .asking = phase { (!canPaste || asksHow) && !isWriting } else { false } }

    @ViewBuilder private var input: some View {
        if case .asking = phase {
            if isWriting {
                TextField("訊息", text: $typed, axis: .vertical)
                    .font(.title3)
                    .lineLimit(4...8)
                    .focused($isTyping)
                    .opacity(isCovered ? 0 : 1)
                    .padding(20)
                    .background(Color(.soft), in: .rect(cornerRadius: 26))
                    .onAppear { isTyping = true }
                    .onChange(of: isTyping) { if !isTyping, typed.isEmpty { isWriting = false } }
            } else {
                VStack(spacing: 12) {
                    if isShowingHow {
                        CopyDemo().padding(.bottom, 20)
                    } else {
                        PasteControl { text in Task { await check(text) } }
                    }
                    TileGrid(columns: 2) {
                        Button { isPickingPhoto = true } label: { Tile(short: "截圖") { Symbol("photo.fill") } }
                        Button { isWriting = true } label: { Tile(short: "自己打") { Symbol("keyboard.fill") } }
                    }
                    .buttonStyle(TileButtonStyle())
                    if !isShowingHow {
                        Button { asksHow = true } label: {
                            Text("怎麼拷貝？").font(.title3.weight(.medium)).frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect)
                        }
                    }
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
