import ScamKit
import SwiftUI

struct RiskView: View {
    @Environment(RiskStore.self) private var risk
    @State private var isChoosingCompanies = false
    @State private var showsEveryBreach = false
    @State private var showsSources = false
    @State private var openBreach: Breach.ID?

    private var relevant: ArraySlice<Breach> { risk.breaches.filter { risk.isFollowed($0) || $0.concernsPeople }.prefix(4) }
    private var daily: FraudStats { risk.snapshot.daily }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 52) {
                    today
                    // News about a company the person uses is why they came, so it moves up.
                    if risk.unseenAlerts > 0 { breaches }
                    stories
                    MethodsSection(stats: risk.snapshot.monthly)
                    if risk.unseenAlerts == 0 { breaches }
                    sources
                }
                .padding(24)
            }
            .refreshable { await risk.refresh() }
            .paper()
            .toolbarVisibility(.hidden, for: .navigationBar)
            .sheet(isPresented: $isChoosingCompanies) { CompanyPicker() }
            .onChange(of: Navigator.shared.arrivals) { isChoosingCompanies = false }
            .navigationDestination(for: CaseStory.self) { CaseStoryView(story: $0) }
        }
        .onAppear { if risk.unseenAlerts > 0 { openBreach = relevant.first { risk.isFollowed($0) }?.id } }
        .onDisappear { risk.markSeen() }
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 0) {
                // The date shows its age when the figures can't be refreshed.
                Text(risk.isOutdated ? "\(daily.date.spokenDay)，現在更新不了" : daily.date.spokenDay).font(.title3.weight(.medium)).foregroundStyle(Color(.quiet))
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) { victims }
                    VStack(alignment: .leading) { victims }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            PeopleField(people: daily.cases)
            Text("被騙走 \(Text("\(daily.loss.spokenMoney)元").fontWeight(.semibold))").font(.title2)
        }
    }

    @ViewBuilder private var victims: some View {
        CountingNumber(value: daily.cases).font(.system(.largeTitle, weight: .semibold).scaled(by: 2).monospacedDigit())
        Text("人報案").font(.title.weight(.semibold))
    }

    private var stories: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("真實案例").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
            StoryCards(stories: Array(risk.snapshot.cases.prefix(5))).padding(.horizontal, -24)
        }
    }

    private var breaches: some View {
        LazyVStack(alignment: .leading, spacing: 24) {
            HStack {
                Text("出事的公司").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { isChoosingCompanies = true } label: {
                    Image(systemName: risk.followed.isEmpty ? "bell" : "bell.fill")
                        .font(.title2.weight(.semibold))
                        .frame(width: 48, height: 48, alignment: .trailing)
                        .contentShape(.rect)
                }
                .foregroundStyle(.tint)
                .accessibilityLabel("選你有在用的公司，出事時通知我")
            }
            ForEach(showsEveryBreach ? risk.breaches : Array(relevant)) { breach in
                BreachRow(breach: breach, isFollowed: risk.isFollowed(breach), isOpen: Binding(
                    get: { openBreach == breach.id },
                    set: { openBreach = $0 ? breach.id : nil }
                ))
            }
            if !showsEveryBreach, relevant.count < risk.breaches.count {
                Button("看全部 \(risk.breaches.count) 件") { withAnimation(.snappy) { showsEveryBreach = true } }.buttonStyle(.bigSecondary)
            }
        }
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { withAnimation(.snappy) { showsSources.toggle() } } label: {
                Label(risk.snapshot.updated.map { "\($0.spokenMoment)更新" } ?? "資料來源", systemImage: "info.circle").frame(minHeight: 44)
            }
            .accessibilityHint("說明資料來源")
            if showsSources { Text("資料來自警政署、證交所、櫃買中心和新聞報導。") }
        }
        .foregroundStyle(Color(.quiet))
    }
}

/// Rolls up from zero the first time it's seen, then from the old number to the new one.
private struct CountingNumber: View {
    let value: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        // Room for the final number, so the words beside it don't slide while it counts.
        Text("\(value)").hidden().overlay(alignment: .leading) {
            Text("\(reduceMotion ? value : shown)").contentTransition(.numericText(value: Double(shown))).fixedSize()
        }
        .accessibilityElement()
        .accessibilityLabel("\(value)")
        .onChange(of: value, initial: true) { withAnimation(.spring(duration: 0.9, bounce: 0.1)) { shown = value } }
    }
}
