import SwiftUI

/// The top of a phone, for showing where things are. Only what the person has to find is drawn in full.
struct DrawnPhone<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        // An overlay, so a page that runs off the bottom can't make the phone taller.
        Color(.soft)
            .overlay(alignment: .top) { content.fixedSize(horizontal: false, vertical: true).padding(.top, 50) }
            .overlay(alignment: .top) { Capsule().fill(.black).frame(width: 82, height: 24).padding(.top, 14) }
            .clipShape(.rect(topLeadingRadius: 46, topTrailingRadius: 46))
            .mask { LinearGradient(stops: [.init(color: .black, location: 0.78), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .frame(maxWidth: 320)
    }
}

/// Words that don't matter here.
struct Ghost: View {
    let width: Double
    var height = 12.0

    var body: some View { Capsule().fill(Color(.quiet).opacity(0.22)).frame(width: width, height: height) }
}

/// The Home Screen, with the one app to open.
struct DrawnHome<Icon: View>: View {
    @ViewBuilder let icon: Icon

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(56), spacing: 16), count: 4), spacing: 22) {
            ForEach(0..<16) { place in
                VStack(spacing: 10) {
                    if place == 6 {
                        icon
                            .font(.system(size: 30))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .clipShape(.rect(cornerRadius: 15))
                            .spot(0)
                    } else {
                        RoundedRectangle(cornerRadius: 15).fill(Color(.quiet).opacity(0.22)).frame(height: 56)
                    }
                    Ghost(width: 34, height: 8)
                }
            }
        }
        .padding(.top, 12)
    }
}

/// A page of 設定, with the one row to press. It arrives at the top and scrolls to the row, as the person has to.
struct DrawnSettings<Row: View>: View {
    let title: String
    /// The rows above it, in groups, by the length of their words.
    let above: [[Double]]
    var scroll = 0.0
    @ViewBuilder let row: Row

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isScrolled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title).font(.title.weight(.bold))
            ForEach(above, id: \.self) { group($0) }
            row
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                .background(Color(.paper), in: .rect(cornerRadius: 26))
            group([120, 96, 80])
        }
        .padding(.horizontal, 18)
        .offset(y: isScrolled ? -scroll : 0)
        .onAppear { withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.8).delay(0.7)) { isScrolled = true } }
    }

    private func group(_ rows: [Double]) -> some View {
        VStack(alignment: .leading, spacing: 34) { ForEach(rows, id: \.self) { Ghost(width: $0) } }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.paper), in: .rect(cornerRadius: 26))
    }
}
