import SwiftUI

/// Large, solid buttons. Green means calling a real person through an official number.
struct ActionButtonStyle: ButtonStyle {
    enum Kind { case call, primary, confirm, secondary }
    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 60)
            .padding(.horizontal, 16)
            .foregroundStyle(kind == .secondary ? Color(.ink) : Color(.onFill))
            .background(background, in: .capsule)
            .contentShape(.capsule)
            .pressed(configuration.isPressed)
    }

    private var background: Color {
        switch kind {
        case .call: Color(.official)
        case .primary: Color(.action)
        case .confirm: Color(.ink)
        case .secondary: Color(.soft)
        }
    }
}

extension ButtonStyle where Self == ActionButtonStyle {
    static var call: ActionButtonStyle { .init(kind: .call) }
    static var bigPrimary: ActionButtonStyle { .init(kind: .primary) }
    static var bigConfirm: ActionButtonStyle { .init(kind: .confirm) }
    static var bigSecondary: ActionButtonStyle { .init(kind: .secondary) }
}

extension View {
    /// Gives under the finger, then springs back.
    func pressed(_ isPressed: Bool) -> some View {
        scaleEffect(isPressed ? 0.96 : 1)
            .brightness(isPressed ? -0.03 : 0)
            .animation(isPressed ? .easeOut(duration: 0.08) : .spring(duration: 0.4, bounce: 0.5), value: isPressed)
    }
}
