import Foundation
import Testing
@testable import SmartCap

/// Refills (the Supply tile's states and the sheets' buttons) and the
/// missed-dose ladder with the trusted contact.
@MainActor
@Suite("Refills and trusted contact")
struct RefillContactTests {
    private func makeModel() -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.ensureSampleSetup()
        return model
    }

    private func daysFromNow(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: Date())!
    }

    // MARK: Supply

    @Test func supplyStatesFollowTheCountThenTheOrder() {
        let model = makeModel()
        model.refillPlan = RefillPlan()
        model.dose.setPillsLeft(20)
        #expect(model.supplyStatus() == .notSetUp)
        model.chooseRefillMethod(.myself)
        #expect(model.supplyStatus() == .good)
        model.dose.setPillsLeft(7)
        #expect(model.supplyStatus() == .orderNow)
        model.dose.setPillsLeft(3)
        #expect(model.supplyStatus() == .orderToday)
        #expect(model.supplyStatus().needsYou)
        model.dose.setPillsLeft(0)
        #expect(model.supplyStatus() == .out)

        // An order in flight wins over the count.
        model.refillPlan.order = RefillOrder(placedAt: Date(), readyAround: daysFromNow(2))
        #expect(model.supplyStatus() == .ordered)
        model.refillPlan.order?.readyAround = daysFromNow(-1)
        #expect(model.supplyStatus() == .shouldBeReady)
        model.refillPlan.order?.readyAround = daysFromNow(-5)
        #expect(model.supplyStatus() == .pickUpBy)
        model.refillPlan.order?.status = .delayed
        #expect(model.supplyStatus() == .delayed)
    }

    @Test func orderingThroughWalgreensConfirmsOrShowsTheError() {
        let model = makeModel()
        model.choosePharmacy(FakePharmacies.all[0])
        model.confirmRefillOrder(textsOn: false)
        #expect(model.refillSheet == .orderConfirmed)
        #expect(model.refillPlan.order != nil)
        #expect(model.refillPlan.textsOff == true)

        model.refillPlan.order = nil
        model.debug.refillOrderFails = true
        model.confirmRefillOrder(textsOn: true)
        #expect(model.refillSheet == .orderError)
        #expect(model.refillPlan.order == nil)
    }

    @Test func gettingARefillAddsTheCountAndUsesARefill() {
        let model = makeModel()
        model.dose.setPillsLeft(2)
        model.refillPlan.order = RefillOrder(placedAt: Date(), readyAround: Date())
        // The first time, the label's number is asked.
        model.receiveRefill(count: 30, refillsLeft: 1)
        #expect(model.dose.state.pillsLeft == 32)
        #expect(model.refillPlan.order == nil)
        #expect(model.refillPlan.refillsLeft == 1)
        #expect(model.refillPlan.lastBottleCount == 30)
        #expect(model.refillSheet == nil)
        // The next one uses the last refill: time to ask for a renewal.
        model.receiveRefill(count: 30, refillsLeft: nil)
        #expect(model.refillPlan.refillsLeft == 0)
        #expect(model.needsRenewal)
        #expect(model.refillSheet == .lastRefill)
        model.renewalAsked()
        #expect(model.refillSheet == nil)
    }

    @Test func theBannerShowsOnceFromTwoDaysAfterSetup() {
        let model = makeModel()
        model.refillPlan = RefillPlan()
        model.setup.setupCompletedAt = Date()
        #expect(!model.showsRefillBanner())
        model.setup.setupCompletedAt = daysFromNow(-2)
        #expect(model.showsRefillBanner())
        model.dismissRefillBanner()
        #expect(!model.showsRefillBanner())
    }

    @Test func testModeNeverCallsThePharmacy() {
        let model = makeModel()
        model.choosePharmacy(FakePharmacies.all[0])
        #expect(TestMode.isOn)
        #expect(model.callPharmacy() == TestMode.description(of: "call Walgreens"))
    }

    // MARK: Missed doses and the trusted contact

    private func seedMisses(_ model: OnboardingModel, count: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var records: [DoseState.DayRecord] = []
        for offset in 1...count {
            var record = DoseState.DayRecord(date: calendar.date(byAdding: .day, value: -offset, to: today)!)
            record.missed = true
            record.status = .missed
            records.append(record)
        }
        model.dose.replaceHistory(records)
        model.dose.setPillsLeft(20)
        model.dose.setCapConnected(true)
    }

    @Test func oneMissIsLevelOneAndNeverMentionsAContact() {
        let model = makeModel()
        seedMisses(model, count: 1)
        #expect(model.missedStreak().count == 1)
        #expect(model.pendingContactSheet() == .missedOnce)
        model.acknowledgeMissedDose()
        #expect(model.pendingContactSheet() == nil)
    }

    @Test func twoMissesOfferSomeoneOnlyWhenNoneIsSetUp() {
        let model = makeModel()
        model.setup.trustedContact = nil
        seedMisses(model, count: 2)
        #expect(model.pendingContactSheet() == .offer)
        model.declineContactOffer()
        #expect(model.pendingContactSheet() == nil)
        #expect(!model.offersNeverAskAgain)
        model.setup.contactOfferDeclines = 2
        #expect(model.offersNeverAskAgain)
    }

    /// "OK" on the first miss answers that one only: the second still asks.
    @Test func answeringTheFirstMissStillOffersSomeoneAfterTheSecond() {
        let model = makeModel()
        model.setup.trustedContact = nil
        let calendar = Calendar.current
        seedMisses(model, count: 1)
        model.acknowledgeMissedDose()
        #expect(model.pendingContactSheet() == nil)
        // The next day is missed too: the same stretch, now two long.
        model.dose.setPhase(.missed)
        var today = DoseState.DayRecord(date: calendar.startOfDay(for: Date()))
        today.missed = true
        today.status = .missed
        model.dose.replaceHistory(model.dose.state.history.filter { !calendar.isDateInToday($0.date) } + [today])
        #expect(model.missedStreak().count == 2)
        #expect(model.pendingContactSheet() == .offer)
        model.declineContactOffer()
        #expect(model.pendingContactSheet() == nil)
    }

    /// The last day of the presentation: yesterday and this morning missed.
    @Test func thePresentationBringsUpTheRealOffer() {
        let model = makeModel()
        model.setup.trustedContact = TrustedContact(name: "Sam", phone: "555 0100", invite: .accepted)
        let before = model.dose.state
        model.missTwoDoses(.init(kind: .offer, date: "Tue Jan 12", minute: 840, pills: 3))
        #expect(model.missedStreak().count == 2)
        #expect(model.dose.state.pillsLeft == 3)
        // Not until Home is in view.
        #expect(model.pendingContactSheet() == nil)
        model.setup.missedSheetAnsweredFor = nil
        #expect(model.pendingContactSheet() == .offer)
        model.finishInvite(name: "Alex")
        #expect(model.setup.trustedContact?.firstName == "Alex")
        #expect(model.setup.trustedContact?.invite == .accepted)
        // Nothing it made up stays behind.
        model.dose.restore(before)
        #expect(model.dose.state == before)
    }

    @Test func twoMissesWithAContactWarnThenTextOnce() {
        let model = makeModel()
        model.setup.trustedContact = TrustedContact(name: "Sam Rivera", phone: "555 0100", invite: .accepted)
        seedMisses(model, count: 2)
        model.checkContactSheet()
        #expect(model.contactSheet == .warning)
        #expect(model.setup.contactDeadline != nil)

        // No answer by the deadline: one text, and the person is told.
        model.contactSheet = nil
        model.setup.contactDeadline = daysFromNow(-1)
        model.checkContactSheet()
        #expect(model.contactSheet == .sent)
        #expect(model.setup.contactDeadline == nil)
        // At most one alert per missed stretch.
        model.contactSheet = nil
        model.checkContactSheet()
        #expect(model.contactSheet == nil)
    }

    @Test func answeringTheWarningSendsNothing() {
        let model = makeModel()
        model.setup.trustedContact = TrustedContact(name: "Sam", phone: "555 0100", invite: .accepted)
        seedMisses(model, count: 2)
        model.checkContactSheet()
        model.warningImOK()
        #expect(model.setup.contactDeadline == nil)
        #expect(model.contactSheet == nil)
        model.checkContactSheet()
        #expect(model.contactSheet == nil)
    }

    @Test func noAlertWhileTheContactIsOffOrTheCapIsOffline() {
        let model = makeModel()
        model.setup.trustedContact = TrustedContact(name: "Sam", phone: "555 0100", invite: .accepted, isOff: true)
        seedMisses(model, count: 2)
        #expect(model.pendingContactSheet() == nil)
        model.setContactOn(true)
        #expect(model.pendingContactSheet() == .warning)
        model.dose.setCapConnected(false)
        #expect(model.pendingContactSheet() == nil)
    }

    @Test func anInviteNotAcceptedAfterThreeDaysAsksAgain() {
        let model = makeModel()
        model.saveInvitedContact(name: "Sam Rivera", phone: "555 0100", now: daysFromNow(-4))
        #expect(model.setup.trustedContact?.hasAccepted == false)
        #expect(model.pendingContactSheet() == .notAccepted)
        model.contactAccepted()
        #expect(model.setup.trustedContact?.hasAccepted == true)
        #expect(model.pendingContactSheet() == nil)
    }

    @Test func testModeNeverTextsTheContact() {
        let model = makeModel()
        model.setup.trustedContact = TrustedContact(name: "Sam Rivera", phone: "555 0100", invite: .accepted)
        #expect(model.messageContact() == TestMode.description(of: "text Sam"))
    }

    @Test func theContactsNameIsShortened() {
        let contact = TrustedContact(name: "Sam Rivera", phone: "1")
        #expect(contact.firstName == "Sam")
        #expect(contact.initials == "SR")
        #expect(contact.hasAccepted)
        #expect(contact.isOn)
    }
}
