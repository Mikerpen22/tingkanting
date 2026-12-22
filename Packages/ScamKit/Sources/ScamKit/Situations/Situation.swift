/// Something that is happening to the person, with the warning signs worth asking about.
public enum Situation: String, CaseIterable, Identifiable, Sendable {
    case call, investing, dating, trading, job, loan, prize, family, threat

    public var id: Self { self }

    /// The situations offered under 「覺得怪怪的」. A phone call has its own entry on the home screen.
    public static let patterns = allCases.filter { $0 != .call }

    /// What nearly every scam ends up asking for. Asked when a message shows no known signs.
    public static let commonAsks: [Sign] = [.askForCode, .handOverCard, .payFirst, .borrowMoney, .investGroup, .paymentLink]

    public var title: String {
        switch self {
        case .call: "接到電話"
        case .investing: "有人找我投資"
        case .dating: "網友跟我談錢"
        case .trading: "網路買賣東西"
        case .job: "找工作"
        case .loan: "借錢、貸款"
        case .prize: "中獎、領補助"
        case .family: "親友跟我借錢"
        case .threat: "有人威脅我"
        }
    }

    public var signs: [Sign] {
        switch self {
        case .call: [.accountCrime, .safeAccount, .secrecy, .transferToPolice, .askForCode, .atmSetting, .newNumber, .borrowMoney, .cashPickup, .remoteStatement, .urgency, .foreignNumber]
        case .investing: [.investGroup, .guaranteedProfit, .installApp, .cashPickup, .payFirst, .secrecy]
        case .dating: [.onlineLove, .investGroup, .borrowMoney, .giftCard, .payFirst, .threat]
        case .trading: [.sellerCheck, .offPlatform, .paymentLink, .atmSetting, .askForCode]
        case .job: [.easyMoney, .handOverCard, .payFirst, .askForCode, .installApp]
        case .loan: [.payFirst, .handOverCard, .askForCode, .installApp]
        case .prize: [.prize, .payFirst, .paymentLink, .askForCode, .handOverCard]
        case .family: [.newNumber, .borrowMoney, .giftCard, .secrecy, .askForCode]
        case .threat: [.threat, .secrecy, .giftCard, .borrowMoney]
        }
    }
}
