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
        PlannedScreen(route: .medicationSchedule, code: "M5", title: "Set a schedule", area: .onboarding,
                      brief: "Part 4, sections 2 and 3", milestone: 3,
                      states: ["Morning or night cards", "I'm not sure", "How many each time"]),
        PlannedScreen(route: .medicationStart, code: "M6", title: "When did you start taking it?", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .medicationPills, code: "M7", title: "How many pills are in the bottle?", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .medicationReview, code: "M8", title: "Review details", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .medicationWatch, code: "M9", title: "Things to watch", area: .onboarding,
                      brief: "Part 4, section 2", milestone: 3),
        PlannedScreen(route: .reason, code: "11.1", title: "What's one reason you're taking this?", area: .onboarding,
                      brief: "Part 11, section 11.1", milestone: 3),
        PlannedScreen(route: .spaceType, code: "§4", title: "What kind of place do you live in?", area: .onboarding,
                      brief: "Part 4, section 4", milestone: 3,
                      states: ["Dorm", "Apartment", "House", "Something else"]),
        PlannedScreen(route: .routineList, code: "§5", title: "Add your routine", area: .onboarding,
                      brief: "Part 4, sections 5 and 6", milestone: 3,
                      states: ["Empty", "1 to 2 items", "3 to 5 items", "§6 · Add a routine sheet"]),
        PlannedScreen(route: .placeDose, code: "§7", title: "Where does your medication fit?", area: .onboarding,
                      brief: "Part 4, section 7", milestone: 4,
                      states: ["Holding area", "Dragging", "Placed", "Bathroom note"]),
        PlannedScreen(route: .anchorTime, code: "7b", title: "When do you usually…?", area: .onboarding,
                      brief: "Part 5, section 5.3", milestone: 4,
                      states: ["It changes a lot", "Different on weekends", "Relation after"]),
        PlannedScreen(route: .addCap, code: "P1–P7", title: "Add your cap", area: .onboarding,
                      brief: "Part 4, sections 9 and 9c", milestone: 5,
                      states: ["P1 · Entry", "P2 · Searching", "P3 · Available caps", "P4 · Hold your phone",
                               "P5 · Press the top", "P6 · Pairing", "P7 · Cap paired",
                               "E1 · Can't find your cap", "E2 · Bluetooth is off",
                               "E3 · Bluetooth permission denied", "E4 · Pairing failed"]),
        PlannedScreen(route: .screwOn, code: "S1–S3", title: "Screw your cap onto your pill bottle", area: .onboarding,
                      brief: "Part 4, section 9b", milestone: 5,
                      states: ["S1 · Screw it on", "S2 · Checking the fit", "S3 · Cap is on", "Count mismatch",
                               "F1 · Not tight enough", "F2 · Doesn't fit", "F3 · Bottle seems empty",
                               "F4 · Lost connection"]),
        PlannedScreen(route: .capTutorial, code: "§10", title: "Here's how your cap opens", area: .onboarding,
                      brief: "Part 4, section 10", milestone: 5,
                      states: ["How it opens", "Try opening it", "Your cap noticed", "All set"]),
        PlannedScreen(route: .trustedContact, code: "§11", title: "Who could you reach out to on a hard day?",
                      area: .onboarding, brief: "Part 4, section 11", milestone: 5),

        // Scan and AR, Part 6.
        PlannedScreen(route: .roomScanned, code: "H3b", title: "Does this look right?", area: .scan,
                      brief: "Part 6, H3b", milestone: 7, states: ["Looks right", "Rescan this room"]),
        PlannedScreen(route: .arRoutine, code: "H3c", title: "Place your routine", area: .scan,
                      brief: "Part 6, H3c and H3c-2", milestone: 8,
                      states: ["Carousel picker", "Fixed picker", "Edit sheet", "H3c-2 · Which furniture is this?"]),
        PlannedScreen(route: .arDose, code: "H3e", title: "Your dose in AR", area: .scan,
                      brief: "Part 6, H3e", milestone: 8,
                      states: ["Ghost bottle", "Keep it here", "Move", "Put your bottle here now?", "Decide later"]),
        PlannedScreen(route: .roomsList, code: "H3d", title: "Rooms list", area: .scan,
                      brief: "Part 6, H3d", milestone: 8),
        PlannedScreen(route: .processing, code: "H5", title: "Mapping your space", area: .scan,
                      brief: "Part 6, H5", milestone: 7),

        // 3D editor, Part 7.
        PlannedScreen(route: .fixModel, code: "Mode 5", title: "Fix your model", area: .editor,
                      brief: "Part 7, section 3", milestone: 9,
                      states: ["Change category", "Remove", "Rescan this room"]),
        PlannedScreen(route: .putItThere, code: "§9", title: "Put your bottle on the kitchen table", area: .editor,
                      brief: "Part 7, section 9", milestone: 9),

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
        PlannedScreen(route: .moodConfirm, code: "Confirm", title: "Saved.", area: .mood,
                      brief: "Part 10, sections 5 and 6", milestone: 14,
                      states: ["Tier 0 · Okay", "Tier 1 · Low day", "Tier 2 · Low for a while",
                               "Tier 3 · Needs help now", "Test mode sheet"]),
        PlannedScreen(route: .weekSoFar, code: "8b", title: "Your week so far", area: .mood,
                      brief: "Part 10, section 8b", milestone: 14,
                      states: ["Mixed week", "Empty week", "Dose changed"]),
        PlannedScreen(route: .dayDetail, code: "8b", title: "Day detail", area: .mood,
                      brief: "Part 10, section 8b", milestone: 14,
                      states: ["Checked in", "Missed day", "Edit", "Inline support link"]),

        // Teaching and motivation, Part 11.
        PlannedScreen(route: .phaseSheet, code: "11.2", title: "Where you are", area: .education,
                      brief: "Part 11, section 11.2", milestone: 15,
                      states: ["Starting", "Adjusting", "Steady", "Dose changed"]),
        PlannedScreen(route: .thisWeek, code: "11.3", title: "This week", area: .education,
                      brief: "Part 11, section 11.3", milestone: 15,
                      states: ["Weeks 0 to 7", "Under-25 safety line", "Reading sheet"]),
        PlannedScreen(route: .feelingNothing, code: "11.4", title: "Feeling nothing yet?", area: .education,
                      brief: "Part 11, section 11.4", milestone: 15),
        PlannedScreen(route: .prescriberSummary, code: "11.6", title: "Your first 6 weeks", area: .education,
                      brief: "Part 11, section 11.6", milestone: 15),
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
