import Foundation
import Testing
@testable import SmartCap

/// The ladder's bookkeeping, Home's cards, the mood journal and the teaching
/// pieces (milestones 10 to 15).
@MainActor
@Suite("Daily use: ladder, Home, mood and teaching")
struct DailyUseTests {
    private func makeModel() -> OnboardingModel {
        let logURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("event-log-\(UUID().uuidString).json")
        let model = OnboardingModel(store: InMemorySpaceStore(), log: EventLog(fileURL: logURL))
        model.ensureSampleSetup(now: day(9, 6))
        return model
    }

    /// A time on December `day`, 2026.
    private func day(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        var parts = DateComponents()
        (parts.year, parts.month, parts.day, parts.hour, parts.minute) = (2026, 12, day, hour, minute)
        return Calendar.current.date(from: parts)!
    }

    // MARK: The schedule on Home

    @Test func theCoordinatorWritesTheSeedWindowToTheDoseState() throws {
        let model = makeModel()
        model.planChanged(.launch, now: day(9, 6))
        let schedule = try #require(model.dose.state.schedule)
        #expect(ScheduleEngine.displayText(schedule.expected) == "8:10")
        #expect(ScheduleEngine.displayText(schedule.opens) == "7:30")
        #expect(ScheduleEngine.displayText(schedule.closes) == "10:00")
        #expect(model.dose.state.anchorName == "Coffee")
        #expect(model.dose.state.spotName == "Kitchen table")
        #expect(model.planOutcome.anchors?.spotAnchorId == model.timeAnchorEntry?.id)
    }

    @Test func homeSaysWhatTheScheduleIsDoing() {
        let model = makeModel()
        model.planChanged(.launch, now: day(9, 6))
        model.dose.startNewDoseDay(at: day(9, 6))
        model.dose.replaceHistory([DoseState.DayRecord(date: day(8, 0), takenAt: day(8, 8, 12))])

        var headline = model.doseHeadline(now: day(9, 6))
        #expect(headline.title == "Next dose around 8:10")
        #expect(headline.detail == "After coffee · Kitchen table")
        #expect(headline.isUpcoming)

        headline = model.doseHeadline(now: day(9, 7, 45))
        #expect(headline.title == "Morning dose")
        #expect(headline.detail == "Around 8:10 · closes 10:00")

        model.dose.setPhase(.aboutToTake, at: day(9, 8, 25))
        #expect(model.doseHeadline(now: day(9, 8, 25)).detail == "Closes in 1 h 35 min")
        #expect(model.doseHeadline(now: day(9, 9, 50)).detail == "Window closes at 10:00")

        model.dose.setPhase(.away, at: day(9, 8, 30))
        #expect(model.doseHeadline(now: day(9, 8, 30)).detail == "We'll remind you when you get back")
    }

    @Test func theFirstDaySaysWhenTheFirstReminderIs() {
        let model = makeModel()
        model.dose.replaceHistory([])
        model.planChanged(.launch, now: day(9, 14))
        model.dose.startNewDoseDay(at: day(9, 14))
        let headline = model.doseHeadline(now: day(9, 14))
        #expect(headline.title == "Your first reminder is around 8:10 tomorrow")
        #expect(headline.detail == "Right after coffee · Kitchen table")
    }

    @Test func aTakenDoseIsMarkedAgainstItsWindow() throws {
        let model = makeModel()
        model.planChanged(.launch, now: day(9, 6))
        model.dose.startNewDoseDay(at: day(9, 6))
        model.dose.setPhase(.aboutToTake, at: day(9, 8, 15))
        model.dose.markTaken(at: day(9, 8, 20))
        var record = try #require(model.dose.state.record(on: day(9, 8)))
        #expect(record.status == .onTime)
        #expect(record.source == .manual)
        #expect(!record.late)

        // The cap saw the pill come out: that is the source.
        model.dose.undoTaken(at: day(9, 8, 21))
        model.dose.markTaken(at: day(9, 8, 22))
        record = try #require(model.dose.state.record(on: day(9, 8)))
        #expect(record.source == .cap)

        // After the window closes, the same day: late.
        model.dose.startNewDoseDay(at: day(9, 6))
        model.dose.markTaken(at: day(9, 11, 30))
        record = try #require(model.dose.state.record(on: day(9, 8)))
        #expect(record.status == .late)
        #expect(record.late)
    }

    @Test func aNewDoseDayKeepsYesterdaysPillOffTheCount() {
        let model = makeModel()
        model.dose.setPillsLeft(25)
        model.dose.setPhase(.aboutToTake, at: day(9, 8, 15))
        model.dose.markTaken(at: day(9, 8, 20))
        #expect(model.dose.state.pillsLeft == 24)
        model.dose.startNewDoseDay(at: day(10, 7, 30))
        #expect(model.dose.state.phase == .upcoming)
        #expect(model.dose.state.pillsLeft == 24)
        #expect(model.dose.state.takenAt == nil)
    }

    @Test func theLadderClockRunsAheadAtTheChosenSpeed() {
        let model = makeModel()
        let real = day(9, 8)
        #expect(model.ladderNow(real) == real)
        model.debug.ladderSpeed = 60
        model.ladderEpoch = (real, real)
        #expect(model.ladderNow(real.addingTimeInterval(60)) == real.addingTimeInterval(3600))
    }

    // MARK: Home's cards

    @Test func aNewHomeShowsOneSetupCardByPriority() {
        let model = makeModel()
        let now = day(9, 12)
        model.setup.setupCompletedAt = now
        #expect(model.isNewHome(now: now))
        #expect(model.homeCard(now: now) == nil)

        model.cap = nil
        #expect(model.homeCard(now: now) == .pairCap)
        // The scan is retired, so skipping it no longer asks for an exact spot.
        model.scanSkipped = true
        #expect(model.homeCard(now: now) == .pairCap)
        model.cap = CapInfo(pillCount: 30, batteryPercent: 100)
        model.setup.capSetupUnfinished = true
        #expect(model.homeCard(now: now) == .finishCapSetup)
        model.bottleReminderPending = true
        #expect(model.homeCard(now: now) == .putBottle(surface: "kitchen table"))
        model.bottleIsThere(true)
        #expect(model.homeCard(now: now) == .finishCapSetup)
        #expect(model.showsCoachLine(now: now))
        // Three dose days later it is a used Home.
        #expect(!model.isNewHome(now: day(12, 12)))
    }

    @Test func aUsedHomeShowsNoCardAndRunningLowShowsOnSupply() {
        let model = makeModel()
        let now = day(9, 14)
        model.ladderEpoch = (Date(), now)
        model.debug.ladderSpeed = 1
        model.debugSeedTakenTimes(.late)
        #expect(model.homeCard() == nil)

        // Running low shows on the Supply tile, not as a card.
        model.dose.setPillsLeft(6)
        #expect(model.homeCard() == nil)
        #expect(model.supplyStatus(now: model.ladderNow()) == .orderNow)
        model.dose.setPillsLeft(3)
        #expect(model.supplyStatus(now: model.ladderNow()) == .orderToday)
    }

    @Test func aRoutineChangeThatMovesTheSpotFlagsIt() {
        let model = makeModel()
        model.ladderEpoch = (Date(), day(20, 14))
        model.setup.setupCompletedAt = day(1, 9)
        // Example 6: the dose after breakfast keeps the kitchen table: no card.
        model.placeDose(at: 4)
        model.routineEdited()
        #expect(model.setup.spotNeedsCheck == nil)
        // The dose after waking up belongs by the bed.
        model.placeDose(at: 1)
        model.routineEdited()
        #expect(model.setup.spotNeedsCheck == true)
        #expect(model.chosenSpotID == "kitchenTable")
        model.dismissSpotCheck()
        #expect(model.setup.spotNeedsCheck == nil)
    }

    // MARK: The mood journal

    @Test func thePhaseFollowsTheStartDateAndADoseChange() {
        let model = makeModel()
        let now = day(30, 12)
        model.setup.treatmentStartDate = day(26, 9)
        #expect(model.treatmentPhase(now: now) == .starting)
        model.setup.treatmentStartDate = day(5, 9)
        #expect(model.treatmentWeek(now: now) == 3)
        #expect(model.treatmentPhase(now: now) == .adjusting)
        #expect(model.phaseChipText(now: now) == "Week 3 · Adjusting")
        model.setup.lastDoseChangeDate = day(28, 9)
        #expect(model.treatmentPhase(now: now) == .starting)
        #expect(model.weekCard(now: now)?.id == "doseChanged")
    }

    @Test func goneStopsTrackingAndUndoBringsItBack() {
        let model = makeModel()
        var draft = MoodDraft()
        draft.mood = 3
        draft.sideEffects = ["Nausea": .mild]
        model.saveMood(draft, for: day(9, 9), now: day(9, 9))
        draft.sideEffects = [:]
        for date in [10, 11, 12] { model.saveMood(draft, for: day(date, 9), now: day(date, 9)) }
        #expect(model.symptomsDue(on: day(12, 9)).map(\.name) == ["Nausea"])

        model.answerStillNoticing(gone: ["Nausea"], kept: [], on: day(12, 9))
        #expect(model.trackedSymptoms(before: day(13, 9)).isEmpty)
        #expect(model.symptomsDue(on: day(12, 9)).isEmpty)
        // Editing the day keeps the answer.
        model.saveMood(draft, for: day(12, 9), now: day(12, 9))
        #expect(model.trackedSymptoms(before: day(13, 9)).isEmpty)

        model.undoClosedSymptoms(on: day(12, 9))
        #expect(model.trackedSymptoms(before: day(13, 9)).map(\.name) == ["Nausea"])
    }

    @Test func trackedSymptomsArePrefilledAndNoneIsSaved() throws {
        let model = makeModel()
        var first = MoodDraft()
        first.mood = 3
        first.sideEffects = ["Nausea": .moderate]
        model.saveMood(first, for: day(9, 9), now: day(9, 9))
        // The next check-in starts with nausea at its last strength.
        var next = model.moodDraft(for: day(10, 9))
        #expect(next.sideEffects["Nausea"] == .moderate)
        // Slid to None: saved as None, not as a symptom.
        next.mood = 4
        next.sideEffects["Nausea"] = nil
        let entry = try #require(model.saveMood(next, for: day(10, 9), now: day(10, 9)))
        #expect(entry.sideEffects.isEmpty)
        let tracked = model.trackedSymptoms(before: day(11, 9))
        #expect(tracked.map(\.name) == ["Nausea"])
        #expect(tracked.first?.noneStreak == 1)
        #expect(model.moodDraft(for: day(11, 9)).sideEffects["Nausea"] == nil)
    }

    @Test func savingACheckInDecidesItsTierAndReplacesTheDaysEntry() throws {
        let model = makeModel()
        let today = day(9, 12)
        model.ladderEpoch = (Date(), today)
        model.setup.treatmentStartDate = day(7, 9)

        var draft = MoodDraft()
        #expect(model.saveMood(draft, for: today) == nil)
        draft.mood = 4
        draft.sleep = 4
        draft.contributors = ["Work"]
        var entry = try #require(model.saveMood(draft, for: today))
        #expect(entry.tier == .okay)
        #expect(entry.thirdKind == .anxiety)
        #expect(!entry.addedLater)
        #expect(MoodWords.summary(entry) == "Good · slept well")
        #expect(model.dose.state.record(on: today)?.mood == 4)

        draft.mood = 2
        entry = try #require(model.saveMood(draft, for: today))
        #expect(entry.tier == .lowDay)
        #expect(model.moodEntries.count == 1)

        draft.sideEffects = ["Nausea": .strong]
        #expect(model.saveMood(draft, for: today)?.tier == .lowForAWhile)
        draft.noneToday = true
        #expect(model.saveMood(draft, for: today)?.sideEffects.isEmpty == true)

        draft.mood = 1
        draft.third = 1
        #expect(model.saveMood(draft, for: today)?.tier == .lowForAWhile)

        // An earlier day is marked as added later, and only the last week can be added.
        let earlier = try #require(model.saveMood(MoodDraft(mood: 3), for: day(6, 12)))
        #expect(earlier.addedLater)
        #expect(model.canAddCheckIn(for: day(2, 12)))
        #expect(!model.canAddCheckIn(for: day(1, 12)))
        // The check-in never touches the dose.
        #expect(model.dose.state.phase != .taken)
    }

    @Test func aWeekListsEveryDayWithWhatHappened() {
        let model = makeModel()
        model.ladderEpoch = (Date(), day(9, 12))   // A Wednesday.
        model.debugSeedMood(.mixedWeek)
        let week = model.week(offset: 0)
        #expect(week.count == 7)
        #expect(week.first?.date == Calendar.current.startOfDay(for: day(7, 0)))
        #expect(week[2].isToday)
        #expect(week[3].isFuture)
        #expect(week[0].entry?.mood == 2)
        #expect(week[1].entry?.mood == 4)
        let last = model.week(offset: 1)
        #expect(last.contains { $0.entry?.addedLater == true })
        #expect(last.contains { $0.record?.missed == true })
    }

    @Test func feelingNothingIsOnlyOfferedWhenMoodIsFlatEarlyOn() {
        let model = makeModel()
        model.ladderEpoch = (Date(), day(9, 12))
        model.setup.treatmentStartDate = day(1, 9)
        #expect(!model.offersFeelingNothing())
        model.debugSeedMood(.flatFive)
        #expect(model.offersFeelingNothing())
        model.setup.treatmentStartDate = Calendar.current.date(byAdding: .day, value: -60, to: day(9, 9))
        #expect(!model.offersFeelingNothing())
    }

    // MARK: Teaching

    @Test func theWeekCardChangesWeeklyAndStaysDismissed() {
        let model = makeModel()
        model.setup.treatmentStartDate = day(1, 9)
        #expect(model.weekCard(now: day(2, 9))?.title == "The first days")
        #expect(model.weekCard(now: day(9, 9))?.title == "It's normal to feel nothing yet")
        model.ladderEpoch = (Date(), day(9, 9))
        model.dismissWeekCard()
        #expect(model.weekCard() == nil)
        model.ladderEpoch = (Date(), day(16, 9))
        #expect(model.weekCard()?.title == "Small changes count")
        #expect(EducationCopy.card(week: 9, watchesAlcohol: true).title == "Alcohol")
        #expect(EducationCopy.card(week: 9, watchesAlcohol: false).title == "Sleep")
    }


    @Test func milestonesMarkTimeNotStreaks() {
        let model = makeModel()
        model.setup.treatmentStartDate = day(1, 9)
        model.checkMilestones(now: day(1, 9))
        #expect(model.milestoneToday == .firstDose)
        model.milestoneToday = nil
        model.checkMilestones(now: day(2, 9))
        #expect(model.milestoneToday == nil)
        // Missed days in between change nothing: a week is a week.
        model.checkMilestones(now: day(9, 9))
        #expect(model.milestoneToday == .firstWeek)
        model.milestoneToday = nil
        model.checkMilestones(now: day(9, 9))
        #expect(model.milestoneToday == nil)
        model.checkMilestones(now: day(23, 9))
        #expect(model.milestoneToday == .weekThree)
        #expect(model.milestoneRows().map(\.milestone) == [.firstWeek, .weekThree])
        model.noteRefill()
        #expect(model.milestoneToday == .firstBottle)
    }

    // MARK: Test mode

    @Test func callsAndTextsDescribeThemselvesInTestMode() {
        #expect(TestMode.isOn)
        let call = SupportAction.call(number: "5550142", name: "5550142")
        #expect(call.testModeLine == "Test mode: this would call 5550142")
        #expect(call.url?.absoluteString == "tel:5550142")
        let text = SupportAction.text(number: "5550100", body: "HI", name: "5550100")
        #expect(text.testModeLine == "Test mode: this would text 5550100 with \u{201C}HI\u{201D}")
        #expect(text.url?.absoluteString == "sms:5550100&body=HI")
    }

    @Test func notificationCopyKeepsTheMedicationNameOffByDefault() {
        let notifications = DoseNotifications()
        var state = DoseState()
        state.medicationName = "Sertraline 50 mg"
        state.spotName = "Kitchen table"
        state.anchorName = "Coffee"
        notifications.state = { state }
        var content = notifications.content(for: .reminder)
        #expect(content.title == "Time for your morning dose")
        #expect(content.body == "It's on the kitchen table, right after coffee.")
        #expect(content.categoryIdentifier == "dose.category.reminder")
        #expect(content.threadIdentifier == "dose")
        #expect(content.interruptionLevel == .timeSensitive)
        #expect(notifications.content(for: .home).body == "Your medication is on the kitchen table.")
        #expect(notifications.content(for: .missed).title == "You missed this morning's dose")
        #expect(notifications.content(for: .capOpen).title == "Your cap is still open")

        state.settings.showNameOnLockScreen = true
        content = notifications.content(for: .reminder)
        #expect(content.title == "Time for your Sertraline 50 mg")
    }
}
