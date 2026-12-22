import ScamKit
import SwiftUI

struct FamilyView: View {
    private static let site = URL(string: "https://mikerpen22.github.io/tingkanting/")!

    @Environment(FamilyStore.self) private var family
    @State private var isPickingPerson = false
    @State private var isEditingPassphrase = false
    @State private var isShowingFilterGuide = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 40) {
                    person
                    TileGrid(columns: 2) {
                        Button { isEditingPassphrase = true } label: {
                            Tile(short: "通關密語", note: family.passphrase.isEmpty ? nil : "約好了") { Symbol(family.passphrase.isEmpty ? "ellipsis.bubble.fill" : "checkmark.bubble.fill") }
                        }
                        Button { isShowingFilterGuide = true } label: { Tile(short: "擋詐騙簡訊") { Symbol("shield.lefthalf.filled") } }
                    }
                    .buttonStyle(TileButtonStyle())
                    about
                }
                .padding(24)
            }
            .paper()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(isPresented: $isPickingPerson) { PersonEditor() }
            .sheet(isPresented: $isEditingPassphrase) { PassphraseEditor() }
            .sheet(isPresented: $isShowingFilterGuide) { FilterGuide() }
            .onChange(of: Navigator.shared.arrivals) { (isPickingPerson, isEditingPassphrase, isShowingFilterGuide) = (false, false, false) }
        }
    }

    private var about: some View {
        VStack(spacing: 0) {
            HStack(spacing: 28) {
                Link(destination: Self.site) { Text("使用說明").frame(minHeight: 44) }
                Link(destination: Self.site.appending(path: "privacy.html")) { Text("隱私權").frame(minHeight: 44) }
            }
            Text("停看聽不是政府的 app。")
        }
        .foregroundStyle(Color(.quiet))
    }

    @ViewBuilder private var person: some View {
        VStack(spacing: 20) {
            FamilyPalms(hasSomeone: family.trusted != nil)
            if let trusted = family.trusted, let url = trusted.callURL {
                Text("有問題，先問\(trusted.name)").font(.largeTitle.weight(.semibold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                CallLink(label: "打給\(trusted.name)", url: url)
                Button { isPickingPerson = true } label: {
                    Text("換人").font(.title3.weight(.medium)).frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect)
                }
            } else {
                Text("有問題，先問誰？").font(.largeTitle.weight(.semibold)).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                Button("選一個人") { isPickingPerson = true }.buttonStyle(.bigPrimary)
            }
        }
        .padding(.top, 24)
    }
}

/// Someone to ask, once they've been chosen. Until then the first hand looks at an empty place.
private struct FamilyPalms: View {
    let hasSomeone: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            PalmView(pose: .listening.looking(6, 1)).frame(width: 128, height: 128)
            if hasSomeone {
                PalmView(pose: .helping.looking(6, -3))
                    .scaleEffect(x: -1)
                    .frame(width: 96, height: 96)
                    .transition(.scale(scale: 0.2, anchor: .bottomLeading).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(duration: 0.5, bounce: 0.4), value: hasSomeone)
    }
}
