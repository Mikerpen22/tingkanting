import AppIntents
import ScamKit
import SwiftUI

/// Checks a message without opening the app.
struct CheckMessageIntent: AppIntent {
    static let title: LocalizedStringResource = "檢查訊息"
    static let description = IntentDescription("看看一則訊息、一段話或一個網址是不是詐騙。")
    static var parameterSummary: some ParameterSummary { Summary("檢查\(\.$message)") }

    @Parameter(title: "訊息", requestValueDialog: "訊息寫什麼？") var message: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        guard message.contains(where: { !$0.isWhitespace }) else { throw $message.needsValueError("訊息寫什麼？") }
        let checked = await AppGroup.check(message)
        return .result(value: checked.assessment.summary, dialog: checked.assessment.dialog, view: VerdictSnippet(message: checked))
    }
}

/// Paired with 「擷取螢幕畫面」 in Shortcuts, this checks whatever is on screen from the Action button or a double tap on the back.
/// It isn't one of the ready-made `Shortcuts`, because on its own it asks for a file, and screenshots live in Photos.
struct CheckScreenshotIntent: AppIntent {
    static let title: LocalizedStringResource = "檢查截圖"
    static let description = IntentDescription("看看截圖裡的訊息是不是詐騙。")
    static var parameterSummary: some ParameterSummary { Summary("檢查\(\.$image)") }

    @Parameter(title: "截圖", supportedContentTypes: [.image], requestValueDialog: "哪一張截圖？") var image: IntentFile

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        // The plain `data` property comes back empty for a file picked in Files.
        guard let picture = try? await image.data(contentType: .image),
              let text = try? await ScreenshotReader.text(in: picture), !text.isEmpty else { throw Unreadable() }
        let checked = await AppGroup.check(text)
        return .result(value: checked.assessment.summary, dialog: checked.assessment.dialog, view: VerdictSnippet(message: checked))
    }

    private struct Unreadable: Error, CustomLocalizedStringResourceConvertible {
        let localizedStringResource: LocalizedStringResource = "這張圖看不到字。換一張，或貼上文字。"
    }
}

extension Assessment {
    /// The card shows why, so Siri only gives the reasons aloud when there's no screen to show it on.
    fileprivate var dialog: IntentDialog { IntentDialog(full: "\(spoken)\(openQuestion ?? "")", supporting: "\(summary)") }

    /// What a shortcut passes on, to a notification for example. The headline alone could be taken for "it's fine".
    fileprivate var summary: String { "\(headline)。\(advice)\(openQuestion ?? "")" }

    /// The app asks this with pictures to tap. Outside it, words have to do.
    var openQuestion: String? { verdict == .nothingFound && !evidence.isEmpty ? "他有跟你要錢或密碼嗎？" : nil }
}

/// The answer inside Siri: the hand, the verdict and the strongest reason.
private struct VerdictSnippet: View {
    let message: CheckedMessage

    var body: some View {
        let assessment = message.assessment
        VStack(spacing: 14) {
            PalmPortrait(pose: assessment.verdict.pose).frame(height: 96)
            VStack(spacing: 6) {
                Text(assessment.headline).font(.title.weight(.semibold)).foregroundStyle(assessment.verdict.tint)
                Text(assessment.reasons.first ?? assessment.openQuestion ?? "不代表安全。").font(.title3.weight(.medium)).foregroundStyle(Color(.ink))
            }
            .multilineTextAlignment(.center)
            Button(intent: OpenCheckIntent(message)) { Text(assessment.reasons.isEmpty ? "繼續檢查" : "看原因").frame(maxWidth: .infinity) }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(Color(.action))
        }
        .padding(24)
    }
}
