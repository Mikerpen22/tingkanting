/// The icons to choose from. The first is the one the app comes with.
enum AppIcon: String, CaseIterable {
    case palm, tea, bear, pineapple, grandma, slipper

    var name: String {
        switch self {
        case .palm: "招手"
        case .tea: "珍珠奶茶"
        case .bear: "台灣黑熊"
        case .pineapple: "鳳梨"
        case .grandma: "阿嬤"
        case .slipper: "藍白拖"
        }
    }
}
