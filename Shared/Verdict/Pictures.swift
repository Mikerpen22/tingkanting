import ScamKit

extension Sign {
    /// A word or two for a tile. `info.heard` is the whole sentence.
    var short: String {
        switch self {
        case .accountCrime: "帳戶涉案"
        case .safeAccount: "安全帳戶"
        case .secrecy: "叫我保密"
        case .transferToPolice: "轉接警察"
        case .remoteStatement: "視訊筆錄"
        case .atmSetting: "操作 ATM"
        case .askForCode: "要驗證碼"
        case .handOverCard: "要提款卡"
        case .cashPickup: "來收現金"
        case .giftCard: "買點數"
        case .installApp: "裝 App"
        case .guaranteedProfit: "穩賺不賠"
        case .investGroup: "進群組"
        case .payFirst: "先付錢"
        case .onlineLove: "網友談錢"
        case .newNumber: "換號碼"
        case .borrowMoney: "借錢"
        case .sellerCheck: "認證賣場"
        case .offPlatform: "私下交易"
        case .easyMoney: "輕鬆高薪"
        case .prize: "中獎"
        case .threat: "威脅我"
        case .recoverMoney: "幫忙追回"
        case .urgency: "一直催"
        case .foreignNumber: "＋號開頭"
        case .paymentLink: "點連結付"
        case .blockedLink, .impostorLink, .riskyLink, .shortLink: "怪網址"
        case .notFrom111: "不是 111"
        case .scamWording: "像詐騙"
        }
    }

    var picture: String {
        switch self {
        case .accountCrime: "creditcard.trianglebadge.exclamationmark.fill"
        case .safeAccount: "lock.shield.fill"
        case .secrecy: "person.2.slash.fill"
        case .transferToPolice: "phone.arrow.right.fill"
        case .remoteStatement: "video.fill"
        case .atmSetting: "rectangle.and.hand.point.up.left.fill"
        case .askForCode: "ellipsis.rectangle.fill"
        case .handOverCard: "creditcard.fill"
        case .cashPickup: "banknote.fill"
        case .giftCard: "giftcard.fill"
        case .installApp: "arrow.down.app.fill"
        case .guaranteedProfit: "chart.line.uptrend.xyaxis"
        case .investGroup: "person.3.fill"
        case .payFirst: "dollarsign.circle.fill"
        case .onlineLove: "heart.fill"
        case .newNumber: "person.crop.circle.badge.questionmark.fill"
        case .borrowMoney: "hand.palm.facing.fill"
        case .sellerCheck: "checkmark.seal.fill"
        case .offPlatform: "bubble.left.and.text.bubble.right.fill"
        case .easyMoney: "briefcase.fill"
        case .prize: "trophy.fill"
        case .threat: "photo.badge.exclamationmark.fill"
        case .recoverMoney: "dollarsign.arrow.trianglehead.counterclockwise.rotate.90"
        case .urgency: "clock.badge.exclamationmark.fill"
        case .foreignNumber: "globe.asia.australia.fill"
        case .paymentLink, .blockedLink, .impostorLink, .riskyLink, .shortLink: "link"
        case .notFrom111: "building.columns.fill"
        case .scamWording: "text.bubble.fill"
        }
    }
}

extension Situation {
    var short: String {
        switch self {
        case .call: "電話"
        case .investing: "投資"
        case .dating: "網友"
        case .trading: "買賣"
        case .job: "工作"
        case .loan: "借貸"
        case .prize: "中獎"
        case .family: "親友借錢"
        case .threat: "威脅"
        }
    }

    var picture: String {
        switch self {
        case .call: "phone.fill"
        case .investing: "chart.line.uptrend.xyaxis"
        case .dating: "heart.fill"
        case .trading: "cart.fill"
        case .job: "briefcase.fill"
        case .loan: "banknote.fill"
        case .prize: "trophy.fill"
        case .family: "person.2.fill"
        case .threat: "photo.badge.exclamationmark.fill"
        }
    }
}

extension Loss {
    var short: String {
        switch self {
        case .transfer: "轉帳"
        case .card: "刷卡"
        case .code: "給驗證碼"
        case .bankCard: "給提款卡"
        case .cash: "給現金"
        case .giftCard: "買點數"
        case .personalData: "給個資"
        case .app: "裝 App"
        case .intimatePhoto: "私密照"
        }
    }

    var picture: String {
        switch self {
        case .transfer: "arrow.left.arrow.right"
        case .card: "creditcard.fill"
        case .code: "ellipsis.rectangle.fill"
        case .bankCard: "creditcard.and.123"
        case .cash: "banknote.fill"
        case .giftCard: "giftcard.fill"
        case .personalData: "person.text.rectangle.fill"
        case .app: "arrow.down.app.fill"
        case .intimatePhoto: "photo.badge.exclamationmark.fill"
        }
    }
}

extension Exposure {
    var picture: String {
        switch self {
        case .name: "person.fill"
        case .phone: "phone.fill"
        case .address: "house.fill"
        case .email: "envelope.fill"
        case .nationalID: "person.text.rectangle.fill"
        case .card: "creditcard.fill"
        case .password: "key.fill"
        case .order: "shippingbox.fill"
        case .photo: "photo.fill"
        }
    }
}
