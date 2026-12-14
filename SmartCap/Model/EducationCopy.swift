import Foundation

// Every medical sentence shown while teaching lives in this file. All of it
// is placeholder copy. // needs clinician review
//
// Sources to check each line against: the medication's patient information
// leaflet, NHS "SSRIs: overview" and "Side effects", and NIMH "Mental Health
// Medications". No line promises a timeline: "many people", "often", "for some".

struct WeekCard: Equatable, Sendable {
    var id: String
    var title: String
    var body: String
    /// The short reading sheet behind "More".
    var paragraphs: [String]
    var linksToSummary = false
}

enum EducationCopy {
    // needs clinician review
    static let startingLine = "The first weeks can feel off. That's common."

    // needs clinician review
    static let under25SafetyLine =
        "Some young people have new or worse dark thoughts in the first weeks. If that happens, tell your prescriber, or call or text 988."

    // needs clinician review
    static let doseChangedCard = WeekCard(
        id: "doseChanged", title: "Your dose changed",
        body: "The first weeks can feel different again.",
        paragraphs: [
            "A new dose can bring back some of the early side effects for a while.",
            "Keep noting how you feel in your check-ins. It helps you and your prescriber see what changed.",
            "Tell your prescriber if something worries you.",
        ]
    )

    // needs clinician review
    private static let weekly: [WeekCard] = [
        WeekCard(
            id: "week0", title: "The first days",
            body: "Side effects like an upset stomach or headaches are common early on and often ease within a couple of weeks. Keep taking it, and tell your prescriber if something worries you.",
            paragraphs: [
                "Many people notice side effects before they notice anything else. That can feel unfair.",
                "For a lot of people they ease as the body gets used to the medication.",
                "If a side effect is strong, or it frightens you, contact your prescriber. Don't wait for it to pass.",
            ]
        ),
        WeekCard(
            id: "week1", title: "It's normal to feel nothing yet",
            body: "SSRIs work slowly. Many people notice small changes after a few weeks, not days.",
            paragraphs: [
                "Not feeling different yet doesn't mean it isn't working.",
                "It often takes several weeks before mood changes show up.",
                "Your check-ins will make small changes easier to see later.",
            ]
        ),
        WeekCard(
            id: "week2", title: "Small changes count",
            body: "Better sleep or a bit more energy can come before mood changes. Your check-ins help you spot them.",
            paragraphs: [
                "For some people, sleep or energy shifts first.",
                "It is easy to forget how last week felt. That is what the mood line is for.",
                "If things are getting worse, not better, tell your prescriber.",
            ]
        ),
        WeekCard(
            id: "week3", title: "Keep the same time",
            body: "Taking it around the same time each day keeps the level in your body steady.",
            paragraphs: [
                "A steady routine is easier to keep than a clock time. That is why your reminder follows your routine.",
                "If your routine changes, you can change it in Settings.",
            ]
        ),
        WeekCard(
            id: "week4", title: "If you miss one",
            body: "Don't double up. Take the next one as usual, and ask your prescriber what's right for you.",
            paragraphs: [
                "Missing a dose happens to almost everyone.",
                "Don't take two to make up for it.",
                "Your prescriber or pharmacist can tell you what to do for your medication.",
            ]
        ),
        WeekCard(
            id: "week5", title: "How's it going?",
            body: "Week 6 is a good time to talk with your prescriber. We'll put together a short summary for you.",
            paragraphs: [
                "Around six weeks, many prescribers like to check how things are going.",
                "Your summary shows your doses, your mood line and any side effects you noted.",
                "Nothing leaves your phone unless you share it.",
            ],
            linksToSummary: true
        ),
        WeekCard(
            id: "week6", title: "Your 6-week summary",
            body: "It's ready when you want it: your doses, your mood line, and the side effects you noted.",
            paragraphs: [
                "You can share it with your prescriber, or just read it yourself.",
                "Nothing leaves your phone unless you tap Share.",
            ],
            linksToSummary: true
        ),
    ]

    // needs clinician review
    private static let rotating: [WeekCard] = [
        WeekCard(
            id: "stopping", title: "Don't stop suddenly",
            body: "Stopping all at once can cause withdrawal-like symptoms. Talk to your prescriber first.",
            paragraphs: [
                "If you want to stop, your prescriber can help you come off it gradually.",
                "Feeling better is a good reason to talk about it, not a reason to stop on your own.",
            ]
        ),
        WeekCard(
            id: "refills", title: "Refills",
            body: "Ask for your next bottle about a week before this one runs out.",
            paragraphs: ["Your cap counts your pills, and Home tells you when about a week is left."]
        ),
        WeekCard(
            id: "sleep", title: "Sleep",
            body: "Sleep and mood affect each other. If your sleep has changed, note it in your check-in.",
            paragraphs: ["If the medication seems to disturb your sleep, ask your prescriber whether the time of day matters."]
        ),
        WeekCard(
            id: "lasting", title: "Side effects that don't go away",
            body: "If a side effect is still bothering you, tell your prescriber. There are often other options.",
            paragraphs: ["You don't have to put up with a side effect to get the benefit. Your prescriber can adjust things."]
        ),
    ]

    // needs clinician review
    private static let alcohol = WeekCard(
        id: "alcohol", title: "Alcohol",
        body: "Alcohol can make low mood and some side effects worse. Ask your prescriber what's sensible for you.",
        paragraphs: ["You marked alcohol as something to watch when you set up your medication."]
    )

    /// The card for a week of treatment. From week 7 on they rotate.
    static func card(week: Int, watchesAlcohol: Bool) -> WeekCard {
        if weekly.indices.contains(week) { return weekly[week] }
        var cards = rotating
        if watchesAlcohol { cards.insert(alcohol, at: 2) }
        return cards[max(week - weekly.count, 0) % cards.count]
    }

    // needs clinician review
    static func phaseLine(_ phase: TreatmentPhase) -> String {
        switch phase {
        case .starting: "Side effects are common, and change is slow"
        case .adjusting: "Many people start to notice small changes"
        case .steady: "Keep going, and check in with your prescriber about how it's working"
        }
    }

    // needs clinician review
    static func stageLine(_ phase: TreatmentPhase) -> String {
        switch phase {
        case .starting: "Early weeks can feel uneven."
        case .adjusting: "This is when many people start to notice a difference."
        case .steady: "Keep going. Check in with your prescriber if something changes."
        }
    }

    // needs clinician review
    static let feelingNothingBody =
        "That's really common in the first weeks. SSRIs often take a while, and side effects can show up before the good parts."

    // needs clinician review
    static let whatYouCanDo = [
        "Keep taking it",
        "Write down side effects in your check-in",
        "Talk to your prescriber if nothing changes by week 6, or sooner if you're worried",
    ]
}

/// A moment that marks showing up over time. Never tied to consecutive days:
/// a missed dose resets nothing.
enum Milestone: String, CaseIterable, Identifiable, Sendable {
    case firstDose, firstWeek, weekThree, weekSix, firstBottle

    var id: String { rawValue }

    var copy: String {
        switch self {
        case .firstDose: "First one logged. Nice."
        case .firstWeek: "One week in. The early weeks are the hardest."
        // needs clinician review
        case .weekThree: "Three weeks. Many people start to notice small changes around now."
        // needs clinician review
        case .weekSix: "Six weeks. A good time to check in with your prescriber."
        case .firstBottle: "Your first bottle, done."
        }
    }

    /// The short form beside "Taken at 8:12".
    var short: String {
        switch self {
        case .firstDose: "First one logged"
        case .firstWeek: "One week in"
        case .weekThree: "Three weeks"
        case .weekSix: "Six weeks"
        case .firstBottle: "First bottle done"
        }
    }

    /// The image slot for its small drawing.
    var art: String { "art.milestone.\(rawValue)" }

    var days: Int? {
        switch self {
        case .firstWeek: 7
        case .weekThree: 21
        case .weekSix: 42
        default: nil
        }
    }
}
