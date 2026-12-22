import SwiftUI

/// 不要點，不要回，先別刪掉, without having to read it. Each picture is crossed out in turn.
struct Donts: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isCrossed = false

    private let things = [("link", "別點"), ("arrowshape.turn.up.left.fill", "別回"), ("trash.fill", "別刪")]

    var body: some View {
        HStack(spacing: 36) {
            ForEach(things.indexed, id: \.element.0) { index, thing in
                VStack(spacing: 8) {
                    Image(systemName: thing.0)
                        .font(.system(size: 36, weight: .semibold))
                        .frame(width: 56, height: 52)
                        .overlay {
                            let line = Cross().trim(to: isCrossed || reduceMotion ? 1 : 0)
                            // The gap in the page's colour keeps the line apart from the picture under it.
                            line.stroke(Color(.paper), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            line.stroke(Color(.danger), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                        }
                        .animation(.easeOut(duration: 0.22).delay(0.35 + 0.16 * Double(index)), value: isCrossed)
                    Text(thing.1).font(.title3.weight(.semibold))
                }
            }
        }
        .onAppear { isCrossed = true }
        .accessibilityHidden(true)
    }
}

private struct Cross: Shape {
    func path(in rect: CGRect) -> Path {
        Path {
            $0.move(to: CGPoint(x: rect.minX + 5, y: rect.minY + 3))
            $0.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.maxY - 3))
        }
    }
}
