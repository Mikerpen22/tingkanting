import Foundation
import Testing
@testable import ScamKit

struct GuidanceTests {
    @Test func everySignIsExplained() {
        for sign in Sign.allCases { #expect(!sign.info.truth.isEmpty) }
    }

    @Test func everyRescueHotlineExistsAndCanBeDialled() {
        for case .call(let id) in Loss.allCases.flatMap(\.steps).compactMap(\.action) {
            #expect(Directory.shared[id]?.phoneURL != nil, "\(id)")
        }
    }

    @Test func officialSitesAreNeverOnTheBlocklist() {
        for domain in Directory.shared.organisations.flatMap(\.domains) {
            #expect(!Blocklist.bundled.contains(host: domain), "\(domain)")
        }
    }

    @Test func oneProofIsAScamAndTwoStrongSignsAddUp() {
        #expect(Assessment(heard: [.safeAccount]).verdict == .scam)
        #expect(Assessment(heard: [.investGroup]).verdict == .suspicious)
        #expect(Assessment(heard: [.investGroup, .borrowMoney]).verdict == .scam)
        #expect(Assessment(heard: [.urgency]).verdict == .nothingFound)
        #expect(Assessment(heard: []).verdict == .nothingFound)
    }
}
