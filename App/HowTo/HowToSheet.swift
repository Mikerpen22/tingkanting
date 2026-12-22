import SwiftUI

/// A demo on a page of its own.
struct HowToSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView { VStack(spacing: 32) { content }.padding(24) }
                .navigationTitle(title)
                .paper()
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("關閉", systemImage: "xmark") { dismiss() } } }
        }
    }
}
