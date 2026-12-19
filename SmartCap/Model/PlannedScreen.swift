import Foundation

/// A screen from the master brief that has a route but no real view yet.
/// The placeholder shows this, and the debug menu's screen list is built from it.
/// When a milestone builds the screen, its row is removed from `all`.
struct PlannedScreen: Equatable, Sendable {
    enum Area: String, CaseIterable, Sendable {
        case onboarding = "Onboarding"
        case scan = "Scan and AR"
        case editor = "3D editor"
        case home = "Home and Settings"
        case mood = "Mood journal"
        case education = "Teaching and motivation"
    }

    let route: Route
    /// The brief's own name for it: "M1", "7b", "H3e".
    let code: String
    let title: String
    let area: Area
    /// Where the brief specifies it: "Part 4, section 2".
    let brief: String
    /// The build-order milestone (Part 14.1) that replaces the placeholder.
    let milestone: Int
    /// The states and sub-screens that share this route.
    var states: [String] = []
    /// True once a milestone has replaced the placeholder with the real screen.
    var isBuilt: Bool { milestone <= PlannedScreen.builtThrough }

    /// The last build-order milestone that is finished.
    static let builtThrough = 16

    /// The next placeholder in the brief's order, within the same area.
    var next: Route? {
        let group = Self.all.filter { $0.area == area }
        guard let index = group.firstIndex(of: self), index + 1 < group.count else { return nil }
        return group[index + 1].route
    }

    /// The placeholders that come before a route in its area, then the route.
    static func trail(to route: Route) -> [Route] {
        guard let screen = route.planned else { return [route] }
        let group = all.filter { $0.area == screen.area }
        guard let index = group.firstIndex(of: screen) else { return [route] }
        return group[...index].map(\.route)
    }

    static let all: [PlannedScreen] = [
        // Onboarding, Part 4.
        PlannedScreen(route: .addMedication, code: "M1", title: "Add a medication", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3,
                      states: ["M2 · Search matches", "Not an SSRI"]),
        PlannedScreen(route: .labelScan, code: "M1b", title: "Scan the label", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3,
                      states: ["Match found", "Can't read it", "Fake label scan"]),
        PlannedScreen(route: .medicationType, code: "M3", title: "Choose the medication type", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .medicationStrength, code: "M4", title: "Choose the strength", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3, states: ["Custom strength"]),
        PlannedScreen(route: .medicationReview, code: "M8", title: "Review details", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .routineList, code: "§5", title: "Add your routine", area: .onboarding,
                      brief: "Part 4, sections 5 and 6", milestone: 3,
                      states: ["Empty", "1 to 2 items", "3 to 5 items", "§6 · Add a routine sheet"]),
        PlannedScreen(route: .addCap, code: "P1–P7", title: "Add your cap", area: .onboarding,
                      brief: "Part 4, sections 9 and 9c", milestone: 5,
                      states: ["P1 · Connect your cap", "P2 · Looking for your cap", "P3 · Select your cap",
                               "P4 · Your cap", "P6 · Connecting", "P7 · Connected",
                               "E1 · Can't find your cap", "E2 · Bluetooth is off",
                               "E3 · Bluetooth permission denied", "E4 · Trouble connecting"]),
        PlannedScreen(route: .screwOn, code: "S1–S3", title: "Screw your cap onto your pill bottle", area: .onboarding,
                      brief: "Part 4, section 9b", milestone: 5,
                      states: ["S1 · Screw it on", "S2 · Checking the fit", "S3 · Cap is on", "Count mismatch",
                               "F1 · Not tight enough", "F2 · Doesn't fit", "F3 · Bottle seems empty",
                               "F4 · Lost connection"]),
        PlannedScreen(route: .capTutorial, code: "§10", title: "Here's how your cap opens", area: .onboarding,
                      brief: "Part 4, section 10", milestone: 5,
                      states: ["How it opens", "Try opening it", "Your cap noticed", "All set"]),

        // Home and Settings, Parts 5 and 9.
        PlannedScreen(route: .reminder, code: "5.8", title: "Reminder", area: .home,
                      brief: "Part 5, section 5.8", milestone: 13,
                      states: ["Anchor time sheet", "Window length", "Reminders", "Different on weekends",
                               "Learn from my cap"]),
        PlannedScreen(route: .support, code: "Support", title: "Support", area: .home,
                      brief: "Part 10, section 7", milestone: 13,
                      states: ["Trusted contact", "Prescriber", "Need help now", "Check-in reminders",
                               "Your reason", "Age range"]),

        // Mood journal, Part 10.
        PlannedScreen(route: .moodCheckIn, code: "Mood 1", title: "How are you feeling?", area: .mood,
                      brief: "Part 10, section 3", milestone: 14,
                      states: ["Starting", "Adjusting", "Steady", "Validation shake"]),
        PlannedScreen(route: .moodFactors, code: "Mood 2", title: "What might be part of it?", area: .mood,
                      brief: "Part 10, section 4", milestone: 14,
                      states: ["Contributors", "Side effects", "How strong?", "Note"]),
        PlannedScreen(route: .moodConfirm, code: "Confirm", title: "Mood logged", area: .mood,
                      brief: "Part 10, sections 5 and 6", milestone: 14,
                      states: ["Saved", "Dose not logged yet"]),

        // Teaching and motivation, Part 11.
        PlannedScreen(route: .phaseSheet, code: "11.2", title: "Where you are", area: .education,
                      brief: "Part 11, section 11.2", milestone: 15,
                      states: ["Starting", "Adjusting", "Steady", "Dose changed"]),
        PlannedScreen(route: .thisWeek, code: "11.3", title: "This week", area: .education,
                      brief: "Part 11, section 11.3", milestone: 15,
                      states: ["Weeks 0 to 7", "Under-25 safety line", "Reading sheet"]),
        PlannedScreen(route: .feelingNothing, code: "11.4", title: "Feeling nothing yet?", area: .education,
                      brief: "Part 11, section 11.4", milestone: 15),
    ]
}

extension Route {
    /// The placeholder's details, or `nil` once the screen is built.
    var planned: PlannedScreen? {
        PlannedScreen.all.first { $0.route == self && !$0.isBuilt }
    }

    /// The brief's details for a route, built or not.
    var catalogued: PlannedScreen? {
        PlannedScreen.all.first { $0.route == self }
    }
}
