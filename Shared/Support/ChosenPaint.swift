import SwiftUI

extension Paint {
    /// For links, buttons and switches. Darker than the hand, so words in it can be read.
    var action: ColorResource {
        switch self {
        case .ocean: .action
        case .sky: .actionSky
        case .violet: .actionViolet
        case .orchid: .actionOrchid
        }
    }
}

extension View {
    /// Everything inside wears the colour the person chose.
    func chosenPaint() -> some View { modifier(ChosenPaint()) }
}

private struct ChosenPaint: ViewModifier {
    @AppStorage(Paint.key, store: AppGroup.defaults) private var paint = Paint.ocean

    func body(content: Content) -> some View { content.environment(\.paint, paint).tint(Color(paint.action)) }
}
