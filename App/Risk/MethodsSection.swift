import ScamKit
import SwiftUI

/// Average loss per case, because the most common scam isn't the most expensive one.
struct MethodsSection: View {
    let stats: FraudStats

    private var methods: [FraudStats.Method] { stats.methods.sorted { $0.averageLoss > $1.averageLoss } }
    private var largest: Int { methods.first?.averageLoss ?? 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let worst = methods.first {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(worst.name)最傷").font(.title.weight(.semibold))
                    Text("\(stats.date.spokenMonth)平均每人").font(.title3.weight(.medium)).foregroundStyle(Color(.quiet))
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            }
            ForEach(methods) { method in
                VStack(alignment: .leading, spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(method.name).fontWeight(.medium)
                            Spacer()
                            amount(method)
                        }
                        VStack(alignment: .leading) {
                            Text(method.name).fontWeight(.medium)
                            amount(method)
                        }
                    }
                    .font(.title3)
                    Bar(share: Double(method.averageLoss) / Double(largest))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func amount(_ method: FraudStats.Method) -> some View {
        Text("\(method.averageLoss.spokenMoney)元").monospacedDigit()
    }
}

/// Grows when it scrolls into view, so the difference between methods is seen as well as read.
private struct Bar: View {
    let share: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false

    var body: some View {
        Capsule()
            .fill(Color(.ink))
            .frame(height: 14)
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in max(14, (width - 48) * (isGrown || reduceMotion ? share : 0)) }
            .onScrollVisibilityChange(threshold: 0.5) { isVisible in
                if isVisible { withAnimation(.spring(duration: 0.8, bounce: 0.18)) { isGrown = true } }
            }
    }
}
