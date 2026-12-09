import Foundation

/// The cap's quiet hours, in minutes after midnight. May wrap past midnight.
struct QuietHours: Equatable, Sendable {
    var start: Int
    var end: Int

    /// 11:30 pm – 7 am.
    static let standard = QuietHours(start: 23 * 60 + 30, end: 7 * 60)

    init(start: Int, end: Int) {
        self.start = start
        self.end = end
    }

    init(_ settings: CapSettings) {
        self.init(start: settings.quietStart, end: settings.quietEnd)
    }

    func contains(_ date: Date, calendar: Calendar) -> Bool {
        let minute = ClockTime(of: date, calendar: calendar).minutes
        if start == end { return false }
        return start < end ? (minute >= start && minute < end) : (minute >= start || minute < end)
    }
}

/// "You usually take it around 8:35": the offer to move the reminder.
struct LearnedSuggestion: Equatable, Sendable {
    enum Days: String, Sendable {
        case everyDay, weekdays, weekends
    }

    var days: Days
    /// The median time the dose was actually taken, to the nearest 5 minutes.
    var usuallyTakenAt: ClockTime
    /// The expected dose time (D) now.
    var currentExpected: ClockTime
    /// The anchor time now, and what "Move it" would set.
    var currentUsualTime: ClockTime
    var suggestedUsualTime: ClockTime
    /// Each day's taken time, in minutes after the start of its dose day,
    /// oldest first: the dots in the card's plot.
    var samples: [Int]

    /// D after "Move it".
    var suggestedExpected: ClockTime { usuallyTakenAt }
}

/// The schedule's rules (Part 5), as pure functions. Tune the numbers here.
enum ScheduleEngine {
    // Offsets from the anchor time T and the expected dose time D, in minutes.
    static let expectedAfterAnchor = 10
    static let expectedBeforeAnchor = 15
    static let opensBeforeExpected = 40
    static let notificationAfterExpected = 10
    static let capSoundAfterExpected = 35
    static let lastCallBeforeClose = 15
    /// A dose this long before the window opens still counts for it.
    static let earlyAllowance = 120

    // Learning.
    static let learningLookbackDays = 7
    static let learningMinimumDays = 5
    static let learningMinimumDaysWhenUnsure = 3
    static let learningThreshold = 20
    static let learningQuietDaysAfterKeep = 14
    static let learningQuietDaysAfterAsking = 3

    // MARK: Time anchor

    /// The activity directly before the dose, or directly after when the dose
    /// is first. Always this activity, even when it is in the bathroom.
    static func timeAnchor(_ routine: [RoutineEntry]) -> (activityId: UUID, relation: ScheduleAnchor.Relation)? {
        guard let dose = routine.firstIndex(where: { $0.isDose }) else { return nil }
        if let before = routine[..<dose].last(where: { !$0.isDose }) {
            return (before.id, .before)
        }
        if let after = routine[(dose + 1)...].first(where: { !$0.isDose }) {
            return (after.id, .after)
        }
        return nil
    }

    /// True when the activity next to the dose is no longer the one the saved
    /// anchor time was asked about, so the time question must be asked again.
    static func needsTimeQuestion(routine: [RoutineEntry], anchor: ScheduleAnchor?) -> Bool {
        guard let current = timeAnchor(routine) else { return false }
        guard let anchor else { return true }
        return current.activityId != anchor.activityId || current.relation != anchor.relation
    }

    // MARK: The window

    /// T for a dose day: the weekend time on Saturday and Sunday, when set.
    static func anchorTime(_ anchor: ScheduleAnchor, on day: Date, calendar: Calendar) -> ClockTime {
        if let weekend = anchor.weekendTime, calendar.isDateInWeekend(day) { return weekend }
        return anchor.usualTime
    }

    /// D as a wall-clock time, from an anchor time.
    static func expectedTime(for usualTime: ClockTime, relation: ScheduleAnchor.Relation) -> ClockTime {
        usualTime.adding(minutes: relation == .before ? expectedAfterAnchor : -expectedBeforeAnchor)
    }

    /// The window whose anchor time falls on `date`'s calendar day.
    static func doseSchedule(
        anchor: ScheduleAnchor,
        settings: ReminderSettings = ReminderSettings(),
        quiet: QuietHours = .standard,
        timeOfDay: DoseTimeOfDay = .morning,
        date: Date,
        calendar: Calendar = .current
    ) -> DoseSchedule {
        let usual = anchorTime(anchor, on: date, calendar: calendar).date(on: date, calendar: calendar)
        let offset = anchor.relation == .before ? expectedAfterAnchor : -expectedBeforeAnchor
        let expected = usual.addingTimeInterval(minutes(offset))
        let opens = expected.addingTimeInterval(minutes(-opensBeforeExpected))
        let closes = expected.addingTimeInterval(minutes(settings.length.minutesAfterExpected))

        var ladder: [LadderStep] = []
        if settings.capLight {
            ladder.append(LadderStep(kind: .capLight, at: expected))
        }
        if settings.notification {
            ladder.append(LadderStep(kind: .notification, at: expected.addingTimeInterval(minutes(notificationAfterExpected))))
        }
        let sound = expected.addingTimeInterval(minutes(capSoundAfterExpected))
        // The cap never makes sound in quiet hours.
        if settings.capSound, sound < closes, !quiet.contains(sound, calendar: calendar) {
            ladder.append(LadderStep(kind: .capSound, at: sound))
        }
        let lastCall = closes.addingTimeInterval(minutes(-lastCallBeforeClose))
        // The last call is skipped when it would land in quiet hours.
        if settings.lastCall, !quiet.contains(lastCall, calendar: calendar) {
            ladder.append(LadderStep(kind: .lastCall, at: lastCall))
        }
        ladder.append(LadderStep(kind: .close, at: closes))
        ladder.sort { $0.at < $1.at }

        return DoseSchedule(
            doseDay: calendar.startOfDay(for: opens),
            expected: expected, opens: opens, closes: closes,
            ladder: ladder, label: timeOfDay.doseLabel
        )
    }

    /// The window that is open now, or the next one to open.
    static func nextWindow(
        now: Date,
        anchor: ScheduleAnchor,
        settings: ReminderSettings = ReminderSettings(),
        quiet: QuietHours = .standard,
        timeOfDay: DoseTimeOfDay = .morning,
        calendar: Calendar = .current
    ) -> DoseSchedule {
        let candidates = (-1...2).compactMap { offset -> DoseSchedule? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { return nil }
            return doseSchedule(
                anchor: anchor, settings: settings, quiet: quiet,
                timeOfDay: timeOfDay, date: day, calendar: calendar
            )
        }
        return candidates.sorted { $0.opens < $1.opens }.first { $0.closes > now }
            ?? doseSchedule(anchor: anchor, settings: settings, quiet: quiet, timeOfDay: timeOfDay, date: now, calendar: calendar)
    }

    /// The window after a given one.
    static func window(
        after schedule: DoseSchedule,
        anchor: ScheduleAnchor,
        settings: ReminderSettings = ReminderSettings(),
        quiet: QuietHours = .standard,
        timeOfDay: DoseTimeOfDay = .morning,
        calendar: Calendar = .current
    ) -> DoseSchedule {
        nextWindow(
            now: schedule.closes, anchor: anchor, settings: settings,
            quiet: quiet, timeOfDay: timeOfDay, calendar: calendar
        )
    }

    // MARK: Taken, late, early

    /// How a dose taken at `takenAt` counts for a window. `nil` means it
    /// belongs to another window: too early for this one, or so late that the
    /// next window's early allowance has begun.
    static func status(takenAt: Date, schedule: DoseSchedule, nextOpens: Date? = nil) -> DoseStatus? {
        let earliest = schedule.opens.addingTimeInterval(minutes(-earlyAllowance))
        if takenAt < earliest { return nil }
        if takenAt < schedule.opens { return .early }
        if takenAt <= schedule.closes { return .onTime }
        if let nextOpens, takenAt >= nextOpens.addingTimeInterval(minutes(-earlyAllowance)) { return nil }
        return .late
    }

    // MARK: Learning

    /// The offer to move the reminder to when the dose is actually taken, or
    /// `nil` when there is nothing to suggest. Never applied automatically.
    static func learnedTime(
        history: [DoseState.DayRecord],
        anchor: ScheduleAnchor,
        settings: ReminderSettings = ReminderSettings(),
        now: Date,
        calendar: Calendar = .current
    ) -> LearnedSuggestion? {
        guard settings.learn else { return nil }
        // Never during the first days after the time was asked or changed.
        if days(from: anchor.askedAt, to: now, calendar: calendar) < learningQuietDaysAfterAsking { return nil }
        // Never again within two weeks of "Keep".
        if let kept = anchor.lastKeptAt, days(from: kept, to: now, calendar: calendar) < learningQuietDaysAfterKeep {
            return nil
        }

        let taken = history
            .filter { $0.takenAt != nil && $0.date <= now }
            .sorted { $0.date < $1.date }

        func suggestion(for days: LearnedSuggestion.Days, usual: ClockTime, records: [DoseState.DayRecord]) -> LearnedSuggestion? {
            let recent = Array(records.suffix(learningLookbackDays))
            let needed = anchor.confidence == .unsure ? learningMinimumDaysWhenUnsure : learningMinimumDays
            guard recent.count >= needed else { return nil }

            let expected = expectedTime(for: usual, relation: anchor.relation)
            // Minutes after the start of the dose day, so a dose after midnight
            // sits after one before it.
            let samples = recent.compactMap { record -> Int? in
                guard let takenAt = record.takenAt else { return nil }
                return Int((takenAt.timeIntervalSince(calendar.startOfDay(for: record.date)) / 60).rounded())
            }
            guard let median = median(samples) else { return nil }
            var difference = median - Double(expected.minutes)
            // A night window's D can sit just before midnight with doses just after it.
            if difference > 720 { difference -= 1440 }
            if difference < -720 { difference += 1440 }
            guard abs(difference) >= Double(learningThreshold) else { return nil }

            let shift = Int((difference / 5).rounded()) * 5
            return LearnedSuggestion(
                days: days,
                usuallyTakenAt: expected.adding(minutes: shift),
                currentExpected: expected,
                currentUsualTime: usual,
                suggestedUsualTime: usual.adding(minutes: shift),
                samples: samples
            )
        }

        guard let weekend = anchor.weekendTime else {
            return suggestion(for: .everyDay, usual: anchor.usualTime, records: taken)
        }
        let weekdays = taken.filter { !calendar.isDateInWeekend($0.date) }
        let weekends = taken.filter { calendar.isDateInWeekend($0.date) }
        return suggestion(for: .weekdays, usual: anchor.usualTime, records: weekdays)
            ?? suggestion(for: .weekends, usual: weekend, records: weekends)
    }

    // MARK: Display

    /// A time as people see it: rounded to the nearest 5 minutes. "8:20"
    static func displayText(_ date: Date, calendar: Calendar = .current) -> String {
        ClockTime(of: date, calendar: calendar).roundedToFive.text
    }

    /// "We'll remind you around 8:20 if you haven't taken it. Your window closes at 10:00."
    static func reminderSentence(for schedule: DoseSchedule, calendar: Calendar = .current) -> String {
        let reminder = schedule.step(.notification)?.at ?? schedule.expected
        return "We'll remind you around \(displayText(reminder, calendar: calendar)) if you haven't taken it. "
            + "Your window closes at \(displayText(schedule.closes, calendar: calendar))."
    }

    // MARK: Helpers

    private static func minutes(_ value: Int) -> TimeInterval { TimeInterval(value * 60) }

    private static func days(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)
        ).day ?? 0
    }

    private static func median(_ values: [Int]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2)
            ? Double(sorted[middle - 1] + sorted[middle]) / 2
            : Double(sorted[middle])
    }
}
