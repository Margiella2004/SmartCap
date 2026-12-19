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
        #expect(GameLink.message(from: #"data: {"type":"scene","scene":"taken","time":"8:58","title":"Taken at 8:58 AM"}"#)
            == .scene(.init(kind: .taken, time: "8:58", title: "Taken at 8:58 AM")))
        #expect(GameLink.message(from: #"data: {"type":"scene","scene":"find"}"#) == .scene(.init(kind: .find)))
        #expect(GameLink.message(from: #"data: {"type":"scene","scene":"somethingElse"}"#) == nil)
        #expect(GameLink.message(from: ": ping") == nil)
        #expect(GameLink.message(from: "data: nonsense") == nil)
    }

    @Test func readsTheGamesDay() throws {
        let calendar = Calendar.current
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 16)))
        let day = GameLink.Scene(kind: .supply, date: "Mon Jan 11", minute: 652).day(after: now)
        #expect(day == calendar.date(from: DateComponents(year: 2027, month: 1, day: 11, hour: 10, minute: 52)))
        // Today still counts, even late in the day.
        let today = GameLink.Scene(kind: .supply, date: "Tue Dec 15", minute: 480).day(after: now)
        #expect(today == calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8)))
        #expect(GameLink.Scene(kind: .supply, date: "someday").day(after: now) == nil)
    }

    @Test func theGamesDayCanBeInThePast() throws {
        let calendar = Calendar.current
        let now = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 20, hour: 9)))
        let day = GameLink.Scene(kind: .reminder, date: "Fri Dec 18", minute: 537).day(after: now)
        #expect(day == calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 8, minute: 57)))
    }

    /// The made-up history fits each day of the game: the pills add up, and
    /// nothing in it makes a pop-up come up over the live screens.
    @Test func theMadeUpHistoryFitsTheGame() throws {
        let calendar = Calendar.current
        func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
            try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9)))
        }
        let first = try date(2026, 12, 18)
        for (day, pills) in [(first, 30), (try date(2026, 12, 29), 19), (try date(2027, 1, 14), 3)] {
            let made = PresentationHistory.before(day)
            #expect(made.start == calendar.startOfDay(for: try date(2026, 11, 23)))
            let today = calendar.startOfDay(for: day)
            #expect(made.doses.allSatisfy { $0.date < today } && made.moods.allSatisfy { $0.date < today })
            let taken = made.doses.filter { $0.takenAt != nil && $0.date >= calendar.startOfDay(for: first) }.count
            #expect(30 - taken == pills)
            #expect(made.doses.last?.takenAt != nil)
            #expect(SymptomTracker.tracked(in: made.moods, before: day).allSatisfy { $0.noneStreak < 2 })
        }
        // A date the story doesn't reach still gets a few weeks.
        #expect(PresentationHistory.before(try date(2027, 6, 9)).moods.count > 14)
    }

    @Test func onlyTheLockScreenCoversTheApp() {
        #expect(GameLink.Scene.Kind.missed.coversApp)
        for kind in [GameLink.Scene.Kind.supply, .shake, .ordered] {
            #expect(!kind.coversApp && kind.isRefill)
        }
    }

    @Test func readsTheTexts() {
        let line = #"data: {"type":"scene","scene":"texts","name":"Alex","texts":[{"mine":false,"text":"Are you okay?"},{"mine":true,"text":"Not really."}]}"#
        #expect(GameLink.message(from: line) == .scene(.init(
            kind: .texts, name: "Alex",
            texts: [.init(mine: false, text: "Are you okay?"), .init(mine: true, text: "Not really.")]
        )))
        #expect(!GameLink.Scene.Kind.offer.coversApp && GameLink.Scene.Kind.texts.coversApp)
    }

    @Test func withinReachDoesNotFlicker() {
        #expect(GameLink.proximity(feet: 3.5, was: .sameHome) == .sameHome)
        #expect(GameLink.proximity(feet: 3, was: .sameHome) == .near)
        #expect(GameLink.proximity(feet: 3.5, was: .near) == .near)
        #expect(GameLink.proximity(feet: 4.1, was: .near) == .sameHome)
    }
}
