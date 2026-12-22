import SwiftUI

/// How far along, at a glance. The step to do now is the long one.
struct StepDots: View {
    let done: Int
    let total: Int
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<total, id: \.self) { step in
                Capsule()
                    .fill(color.opacity(step <= done ? 1 : 0.25))
                    .frame(width: step == done ? 34 : 12, height: 12)
            }
        }
    }
}
