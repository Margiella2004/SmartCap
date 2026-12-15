import Foundation

/// Teaching and motivation through the treatment phases (Part 11).
extension OnboardingModel {
    /// "Week 3 · Adjusting", or "Day 1" on the day they start.
    func phaseChipText(now: Date = Date()) -> String? {
        guard setup.treatmentStartDate != nil else { return nil }
        if treatmentDay(now: now) == 1, !doseRecentlyChanged { return "Day 1" }
        return "Week \(treatmentWeek(now: now)) · \(treatmentPhase(now: now).rawValue.capitalized)"
    }

    /// True the first time Home opens in a new phase.
    func phaseJustChanged(now: Date = Date()) -> Bool {
        let phase = treatmentPhase(now: now).rawValue
        guard setup.lastSeenPhase != phase else { return false }
        let changed = setup.lastSeenPhase != nil
        setup.lastSeenPhase = phase
        saveProgress()
        return changed
    }

    /// Home's "This week" card, unless this week's was dismissed. Monthly in Steady.
    func weekCard(now: Date = Date()) -> WeekCard? {
        guard setup.treatmentStartDate != nil else { return nil }
        if doseRecentlyChanged, treatmentPhase(now: now) == .starting, setup.dismissedWeekCard != -1 {
            return EducationCopy.doseChangedCard
        }
        let week = treatmentWeek(now: now)
        guard forcedWeek != nil || setup.dismissedWeekCard != week else { return nil }
        if forcedWeek == nil, week > 7, week % 4 != 0 { return nil }
        return EducationCopy.card(week: week, watchesAlcohol: setup.medication.watchFor.contains(.alcohol))
    }

    func dismissWeekCard(now: Date = Date()) {
        let card = weekCard(now: now)
        setup.dismissedWeekCard = card?.id == EducationCopy.doseChangedCard.id ? -1 : treatmentWeek(now: now)
        forcedWeek = nil
        log.record("week_card_dismissed", ["card": card?.id ?? ""])
        saveProgress()
    }

    // MARK: Milestones

    /// Called when a dose is taken: at most one milestone, shown once.
    func checkMilestones(now: Date = Date()) {
        var shown = Set(setup.shownMilestones ?? [])
        let days = (treatmentDay(now: now) ?? 1) - 1
        var due: Milestone?
        if !shown.contains(Milestone.firstDose.rawValue) {
            due = .firstDose
        } else {
            // The latest one that has come due and hasn't been shown.
            due = [Milestone.weekSix, .weekThree, .firstWeek].first { milestone in
                !shown.contains(milestone.rawValue) && days >= (milestone.days ?? .max)
            }
        }
        guard let due else { return }
        // Earlier ones that were passed over don't come back later.
        for milestone in Milestone.allCases where (milestone.days ?? .max) <= (due.days ?? -1) {
            shown.insert(milestone.rawValue)
        }
        shown.insert(due.rawValue)
        setup.shownMilestones = shown.sorted()
        showMilestone(due)
        saveProgress()
    }

    func showMilestone(_ milestone: Milestone) {
        milestoneToday = milestone
        Haptics.play(.success)
        log.record("milestone_shown", ["milestone": milestone.rawValue])
    }

    /// "New bottle": the first refill is a milestone too.
    func noteRefill() {
        var shown = Set(setup.shownMilestones ?? [])
        guard !shown.contains(Milestone.firstBottle.rawValue) else { return }
        shown.insert(Milestone.firstBottle.rawValue)
        setup.shownMilestones = shown.sorted()
        showMilestone(.firstBottle)
        saveProgress()
    }

    /// Milestones that have happened, with their dates, for the history list.
    func milestoneRows() -> [(milestone: Milestone, date: Date)] {
        guard let start = setup.treatmentStartDate else { return [] }
        let shown = Set(setup.shownMilestones ?? [])
        return Milestone.allCases.compactMap { milestone in
            guard shown.contains(milestone.rawValue), let days = milestone.days,
                  let date = Calendar.current.date(byAdding: .day, value: days, to: start) else { return nil }
            return (milestone, date)
        }
    }

    // MARK: The prescriber summary

}
