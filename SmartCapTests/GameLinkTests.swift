import Foundation
import Testing
@testable import SmartCap

/// The link to the Afterlight game, used when presenting.
@Suite("Game link")
struct GameLinkTests {
    @Test func readsTheGamesMessages() {
        #expect(GameLink.message(from: #"data: {"type":"finder","feet":12.4,"bearing":-30}"#)
            == .finder(.init(feet: 12.4, bearing: -30)))
        #expect(GameLink.message(from: #"data: {"type":"gone"}"#) == .gone)
        #expect(GameLink.message(from: ": ping") == nil)
        #expect(GameLink.message(from: "data: nonsense") == nil)
    }

    @Test func withinReachDoesNotFlicker() {
        #expect(GameLink.proximity(feet: 3.5, was: .sameHome) == .sameHome)
        #expect(GameLink.proximity(feet: 3, was: .sameHome) == .near)
        #expect(GameLink.proximity(feet: 3.5, was: .near) == .near)
        #expect(GameLink.proximity(feet: 4.1, was: .near) == .sameHome)
    }
}
