import AppIntents

struct SuspiciousCallIntent: AppIntent {
    static let title: LocalizedStringResource = "接到怪電話"
    static let description = IntentDescription("點對方說的話，看看是不是詐騙。")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        Navigator.shared.show(.checklist(.call))
        return .result()
    }
}

struct AlreadyScammedIntent: AppIntent {
    static let title: LocalizedStringResource = "我被騙了"
    static let description = IntentDescription("一步一步處理：打 165、停卡、備案。")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        Navigator.shared.show(.losses)
        return .result()
    }
}

/// Ready to use without setting anything up: Siri, Spotlight, the Shortcuts app and the Action button.
struct Shortcuts: AppShortcutsProvider {
    static let shortcutTileColor: ShortcutTileColor = .blue

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckMessageIntent(),
            phrases: ["\(.applicationName)這是詐騙嗎", "用\(.applicationName)檢查訊息", "\(.applicationName)幫我看訊息"],
            shortTitle: "檢查訊息", systemImageName: "message.fill"
        )
        AppShortcut(
            intent: SuspiciousCallIntent(),
            phrases: ["\(.applicationName)我接到怪電話", "用\(.applicationName)檢查電話", "\(.applicationName)這通電話是詐騙嗎"],
            shortTitle: "接到怪電話", systemImageName: "phone.fill"
        )
        AppShortcut(
            intent: AlreadyScammedIntent(),
            phrases: ["\(.applicationName)我被騙了", "\(.applicationName)我被詐騙了"],
            shortTitle: "我被騙了", systemImageName: "bandage.fill"
        )
    }
}
