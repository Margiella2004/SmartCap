import Foundation
import Testing
@testable import SmartCap

@MainActor
private final class RecordingScheduler: NotificationScheduler {
    var calls: [DoseSchedule?] = []
    func reschedule(for schedule: DoseSchedule?, plan: Plan) { calls.append(schedule) }
}

/// How the schedule, the pins and the spot stay in agreement (Part 8).
@Suite("RoutineCoordinator")
@MainActor
struct RoutineCoordinatorTests {
    let calendar = ScheduleEngineTests.calendar()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func make(
        _ plan: Plan, scheduler: RecordingScheduler? = nil, log: EventLog? = nil, fileURL: URL? = nil
    ) -> (RoutineCoordinator, DoseStore) {
        let dose = DoseStore()
        let coordinator = RoutineCoordinator(
            plan: plan, dose: dose, log: log, scheduler: scheduler, fileURL: fileURL, calendar: calendar
        )
        return (coordinator, dose)
    }

    @Test("Example 1, the seed: Home's state follows the plan")
    func seedWritesDoseState() throws {
        let scheduler = RecordingScheduler()
        let logURL = FileManager.default.temporaryDirectory.appendingPathComponent("log-\(UUID().uuidString).jsonl")
        let log = EventLog(fileURL: logURL, defaults: UserDefaults(suiteName: "rc-\(UUID().uuidString)")!)
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)), scheduler: scheduler, log: log)

        let outcome = coordinator.recompute(reason: .onboarding, now: at(8, 6))
        let schedule = try #require(dose.state.schedule)
        #expect(schedule.opens == at(8, 7, 30))
        #expect(schedule.expected == at(8, 8, 10))
        #expect(schedule.closes == at(8, 10))
        #expect(dose.state.anchorName == "Coffee")
        #expect(dose.state.spotName == "Kitchen table")
        #expect(dose.state.roomName == "Kitchen")

        #expect(outcome.suggestion?.isSaved == true)
        #expect(outcome.anchors?.timeAnchorId == coordinator.plan.scheduleAnchor?.activityId)
        #expect(outcome.anchors?.spotAnchorId == coordinator.plan.scheduleAnchor?.activityId)
        #expect(!outcome.needsTimeQuestion)
        #expect(!outcome.spotInvalidated)

        #expect(scheduler.calls.count == 1)
        #expect(scheduler.calls.first == schedule)
        #expect(log.events.last?.name == "recompute")
        #expect(log.events.last?.details["reason"] == "onboarding")
    }

    @Test("Example 2, night: the time anchor is in the bathroom, the spot is the nightstand")
    func nightAnchorsDiffer() throws {
        let teeth = RoutineEntry.activity("Brush teeth", in: "bathroom")
        let bed = RoutineEntry.activity("Go to bed", in: "bedroom")
        let plan = Plan(
            timeOfDay: .night,
            routine: [.activity("Dinner", in: "kitchen"), .activity("Wind down", in: "livingRoom"), teeth, .dose(), bed],
            scheduleAnchor: ScheduleAnchor(
                activityId: teeth.id, relation: .before, usualTime: ClockTime(22, 30), askedAt: at(1, 9)
            )
        )
        let (coordinator, dose) = make(plan)
        let outcome = coordinator.recompute(reason: .onboarding, now: at(8, 12))
        #expect(outcome.anchors?.timeAnchorId == teeth.id)
        #expect(outcome.anchors?.spotAnchorId == bed.id)
        #expect(dose.state.anchorName == "Brush teeth")
        #expect(dose.state.spotName == "Nightstand")
        let schedule = try #require(dose.state.schedule)
        #expect(schedule.opens == at(8, 22))
        #expect(schedule.closes == at(9, 0, 30))
        #expect(schedule.label == "Night dose")
        #expect(schedule.step(.lastCall) == nil)
    }

    @Test("Example 5, learning: Move it changes only the anchor time")
    func moveIt() throws {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        coordinator.recompute(reason: .onboarding, now: at(11, 12))
        let history = [(8, 32), (8, 41), (8, 35), (8, 29), (8, 38)].enumerated().map { index, time in
            DoseState.DayRecord(
                date: calendar.startOfDay(for: at(7 + index, 12)), takenAt: at(7 + index, time.0, time.1)
            )
        }
        let anchor = try #require(coordinator.plan.scheduleAnchor)
        let suggestion = try #require(
            ScheduleEngine.learnedTime(history: history, anchor: anchor, now: at(11, 12), calendar: calendar)
        )
        let pins = coordinator.plan.pins
        let spot = coordinator.plan.bottleSpot

        coordinator.moveReminder(to: suggestion, now: at(11, 12))
        #expect(coordinator.plan.scheduleAnchor?.usualTime == ClockTime(8, 25))
        #expect(coordinator.plan.scheduleAnchor?.confidence == .learned)
        #expect(dose.state.schedule?.expected == at(12, 8, 35))
        #expect(coordinator.plan.pins == pins)
        #expect(coordinator.plan.bottleSpot == spot)

        // "Keep" silences the suggestion for two weeks.
        coordinator.keepReminder(now: at(12, 9))
        let kept = try #require(coordinator.plan.scheduleAnchor)
        #expect(ScheduleEngine.learnedTime(history: history, anchor: kept, now: at(20, 9), calendar: calendar) == nil)
    }

    @Test("Example 6: moving the dose after breakfast asks the time again and keeps the spot")
    func routineEdit() throws {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        coordinator.recompute(reason: .onboarding, now: at(8, 6))

        let outcome = coordinator.update(reason: .routineChanged, now: at(8, 6)) { plan in
            let dose = plan.routine.remove(at: plan.dosePosition!)
            plan.routine.append(dose)
        }
        #expect(outcome.needsTimeQuestion)
        #expect(dose.state.anchorName == "Breakfast")
        // The old time stands until the question is answered.
        #expect(dose.state.schedule?.expected == at(8, 8, 10))
        // The spot is the same table, so nothing about it is flagged.
        #expect(!outcome.spotInvalidated)
        #expect(outcome.suggestion?.objectId == "kitchenTable")

        // Answering the question: breakfast at 8:15.
        let breakfast = try #require(coordinator.plan.routine.first { $0.name == "Breakfast" })
        let answered = coordinator.update(reason: .routineChanged, now: at(8, 6)) { plan in
            plan.scheduleAnchor = ScheduleAnchor(
                activityId: breakfast.id, relation: .before, usualTime: ClockTime(8, 15), askedAt: at(8, 6)
            )
        }
        #expect(!answered.needsTimeQuestion)
        #expect(dose.state.schedule?.expected == at(8, 8, 25))
    }

    @Test("Changing the anchor time mid-window leaves today's window alone")
    func anchorTimeChangeKeepsTheOpenWindow() {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        coordinator.recompute(reason: .onboarding, now: at(8, 9))
        #expect(dose.state.schedule?.closes == at(8, 10))

        coordinator.update(reason: .anchorTimeChanged, now: at(8, 9)) { $0.scheduleAnchor?.usualTime = ClockTime(9) }
        #expect(dose.state.schedule?.closes == at(8, 10))
        #expect(dose.state.spotName == "Kitchen table")

        // The next dose day uses the new time.
        coordinator.recompute(reason: .launch, now: at(8, 10, 1))
        #expect(dose.state.schedule?.expected == at(9, 9, 10))

        // Outside a window the change applies at once.
        coordinator.update(reason: .anchorTimeChanged, now: at(8, 12)) { $0.scheduleAnchor?.usualTime = ClockTime(7) }
        #expect(dose.state.schedule?.expected == at(9, 7, 10))
    }

    @Test("Deleting an activity removes its pins; the saved spot stays")
    func deletingAnActivity() {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        let outcome = coordinator.update(reason: .routineChanged, now: at(8, 6)) { plan in
            plan.routine.removeAll { $0.name == "Coffee" }
        }
        #expect(outcome.removedPins == 1)
        #expect(coordinator.plan.pins.count == 3)
        #expect(coordinator.plan.bottleSpot?.objectId == "kitchenTable")
        #expect(outcome.needsTimeQuestion)
        #expect(dose.state.anchorName == "Brush teeth")
    }

    @Test("Fix your model: removing the spot's furniture clears the spot and suggests a new one")
    func removingTheSpotsFurniture() {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        coordinator.recompute(reason: .onboarding, now: at(8, 6))

        var space = SpaceModel.premade
        space.objects.removeAll { $0.id == "kitchenTable" }
        let outcome = coordinator.setSpace(space, now: at(8, 6))
        #expect(outcome.spotInvalidated)
        #expect(coordinator.plan.bottleSpot == nil)
        // Coffee's and breakfast's pins went with the table.
        #expect(outcome.removedPins == 2)
        // With no pin, coffee falls back to the kitchen's first clear top.
        #expect(outcome.suggestion?.objectId == "farCounter")
        #expect(outcome.suggestion?.isSaved == false)
        #expect(dose.state.spotName == "Far counter")
    }

    @Test("Moving the bottle changes the spot and nothing about the reminder")
    func movingTheBottle() {
        let (coordinator, dose) = make(.seed(askedAt: at(1, 9)))
        coordinator.recompute(reason: .onboarding, now: at(8, 6))
        let schedule = dose.state.schedule

        let outcome = coordinator.update(reason: .bottleMoved, now: at(8, 6)) { plan in
            plan.bottleSpot = BottleSpot(objectId: "nightstand", roomId: "bedroom", source: .editorDragged)
        }
        #expect(dose.state.spotName == "Nightstand")
        #expect(dose.state.roomName == "Bedroom")
        #expect(dose.state.schedule == schedule)
        #expect(dose.state.anchorName == "Coffee")
        #expect(!outcome.needsTimeQuestion)
    }

    @Test("No anchor time yet: a spot, but no schedule")
    func noAnchorTime() {
        var plan = Plan.seed()
        plan.scheduleAnchor = nil
        plan.bottleSpot = nil
        let (coordinator, dose) = make(plan)
        let outcome = coordinator.recompute(reason: .onboarding, now: at(8, 6))
        #expect(outcome.schedule == nil)
        #expect(dose.state.schedule == nil)
        #expect(outcome.needsTimeQuestion)
        #expect(outcome.suggestion?.objectId == "kitchenTable")
    }

    @Test("The plan is saved and loaded again")
    func persistence() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("plan-\(UUID().uuidString).json")
        let (coordinator, _) = make(.seed(askedAt: at(1, 9)), fileURL: url)
        coordinator.update(reason: .anchorTimeChanged, now: at(8, 12)) { $0.scheduleAnchor?.usualTime = ClockTime(9, 5) }

        let reloaded = RoutineCoordinator(dose: DoseStore(), fileURL: url, calendar: calendar)
        #expect(reloaded.plan == coordinator.plan)
        #expect(reloaded.plan.scheduleAnchor?.usualTime == ClockTime(9, 5))
    }

    @Test("The earlier onboarding's routine maps onto the new model")
    func bridgeFromTheOldRoutine() throws {
        let entries = RoutineItem.seed().map(\.entry)
        #expect(entries.map(\.name) == ["Wake up", "Brush teeth", "Coffee", "Your dose", "Breakfast"])
        #expect(entries[2].roomId == "kitchen")
        #expect(entries[3].isDose)
        let anchor = try #require(ScheduleEngine.timeAnchor(entries))
        #expect(anchor.activityId == entries[2].id)
        #expect(SpotEngine.suggestSpot(routine: entries, space: .premade)?.objectId == "kitchenTable")
    }
}
