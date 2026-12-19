import Foundation

/// A room the routine can happen in. Which ones are offered depends on the space type.
struct SpaceRoom: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
}

extension SpaceType {
    enum Choice: String, CaseIterable, Identifiable, Sendable {
        case dorm, apartment, house, other

        var id: String { rawValue }

        var title: String {
            switch self {
            case .dorm: "Dorm"
            case .apartment: "Apartment"
            case .house: "House"
            case .other: "Something else"
            }
        }

        var detail: String? {
            switch self {
            case .dorm: "One room, maybe a shared bathroom"
            case .apartment: "A few rooms of your own"
            case .house: "Several rooms, maybe shared"
            case .other: nil
            }
        }
    }

    var choice: Choice {
        switch self {
        case .dorm: .dorm
        case .apartment: .apartment
        case .house: .house
        case .other: .other
        }
    }

    /// The rooms offered in the routine form. "Something else" uses the apartment's.
    var rooms: [SpaceRoom] {
        let apartment = [
            SpaceRoom(id: "bedroom", name: "Bedroom"),
            SpaceRoom(id: "bathroom", name: "Bathroom"),
            SpaceRoom(id: "kitchen", name: "Kitchen"),
            SpaceRoom(id: "livingRoom", name: "Living room"),
        ]
        switch self {
        case .dorm:
            return [
                SpaceRoom(id: "dormRoom", name: "Dorm room"),
                SpaceRoom(id: "bathroom", name: "Bathroom"),
                SpaceRoom(id: "commonArea", name: "Common area"),
                SpaceRoom(id: "kitchenette", name: "Kitchenette"),
            ]
        case .apartment, .other:
            return apartment + [SpaceRoom(id: "entryway", name: "Entryway")]
        case .house:
            return apartment + [SpaceRoom(id: "office", name: "Office"), SpaceRoom(id: "entryway", name: "Entryway")]
        }
    }

    /// The premade 3D model for this kind of place, with every room.
    var model: SpaceModel {
        switch self {
        case .dorm: .premadeDorm
        case .house: .premadeHouse
        case .apartment, .other: .premade
        }
    }

    /// The model for a routine. A dorm's common area and kitchenette are only
    /// there when the routine uses them.
    func model(for routine: [RoutineEntry]) -> SpaceModel {
        guard case .dorm = self else { return model }
        let used = Set(routine.map(\.roomId))
        let optional: Set<String> = ["commonArea", "kitchenette"]
        var space = model
        space.rooms.removeAll { optional.contains($0.id) && !used.contains($0.id) }
        let kept = Set(space.rooms.map(\.id))
        space.objects.removeAll { !kept.contains($0.roomId) }
        return space
    }
}

/// The preset activities for the routine form, and where each usually happens.
enum RoutinePresets {
    static func names(for time: DoseTimeOfDay) -> [String] {
        switch time {
        case .morning:
            ["Wake up", "Brush teeth", "Shower", "Coffee", "Breakfast", "Get dressed", "Leave for class/work"]
        case .night:
            ["Dinner", "Wash up", "Brush teeth", "Wind down", "Read", "Go to bed"]
        }
    }

    /// The usual room for a preset in this kind of place, or `nil` for a custom activity.
    static func defaultRoomId(for activity: String, in space: SpaceType) -> String? {
        let isDorm = space.choice == .dorm
        switch activity.lowercased() {
        case "brush teeth", "shower", "wash up":
            return "bathroom"
        case "coffee", "breakfast", "dinner":
            // A dorm's kitchenette is optional, so food defaults to the room itself.
            return isDorm ? "dormRoom" : "kitchen"
        case "wake up", "go to bed", "get dressed", "read":
            return isDorm ? "dormRoom" : "bedroom"
        case "wind down":
            return isDorm ? "dormRoom" : "livingRoom"
        case "leave for class/work":
            return isDorm ? "dormRoom" : "entryway"
        default:
            return nil
        }
    }
}

/// Someone the person chose to reach out to. Never contacted automatically.
struct TrustedContact: Codable, Equatable, Sendable {
    var name: String
    var phone: String
    /// `nil` for contacts saved before invites existed: treated as accepted.
    var invite: InviteStatus?
    var invitedAt: Date?
    /// The Settings toggle. Off keeps the person but sends nothing.
    var isOff: Bool?

    enum InviteStatus: String, Codable, Sendable { case waiting, accepted }

    var hasAccepted: Bool { invite != .waiting }
    var isOn: Bool { isOff != true }
    var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

/// The prescriber's name, and a phone number or a portal link.
struct PrescriberContact: Codable, Equatable, Sendable {
    var name: String
    var contact: String

    var isLink: Bool { contact.lowercased().hasPrefix("http") || contact.contains(".") && !contact.contains(" ") && contact.rangeOfCharacter(from: .letters) != nil }
}

/// Everything the new onboarding collects.
struct SetupState: Codable, Equatable, Sendable {
    /// Answers that came from scanning the bottle's label.
    enum LabelField: String, Codable, Sendable {
        case medication, form, strength, quantity
    }

    enum StartChip: String, CaseIterable, Identifiable, Sendable {
        case today, thisWeek, fewWeeks, overTwoMonths

        var id: String { rawValue }

        var title: String {
            switch self {
            case .today: "Today"
            case .thisWeek: "This week"
            case .fewWeeks: "A few weeks ago"
            case .overTwoMonths: "Over 2 months ago"
            }
        }

        var daysAgo: Int {
            switch self {
            case .today: 0
            case .thisWeek: 3
            case .fewWeeks: 21
            case .overTwoMonths: 70
            }
        }
    }

    static let activityLimits = 3...5
    static let reasonLimit = 120

    var medication = MedicationDraft()
    var bottleCount = 30
    /// Drives the treatment phase everywhere. `nil` until M6 is answered.
    var treatmentStartDate: Date?
    var timeOfDay: DoseTimeOfDay?
    var reason: String?
    /// "Not now" on the Home card that asks for someone to reach out to.
    var trustedContactCardDismissed: Bool?
    var spaceType: SpaceType?
    /// The activities, in order. The dose joins them in "Place your dose".
    var routine: [RoutineEntry] = []
    /// Rooms the person named themselves with "Other room".
    var customRooms: [SpaceRoom] = []
    var labelFields: Set<LabelField> = []
    /// The answer to "When do you usually…?" (7b).
    var scheduleAnchor: ScheduleAnchor?
    /// "Who could you reach out to on a hard day?" Name and phone only.
    var trustedContact: TrustedContact?
    /// "I keep it somewhere else": the person's own words for where the
    /// bottle lives, used in place of the recommended spot.
    var bottleSpotNote: String?
    /// The surface picked on "Where to keep it": "nightstand". `nil` is the
    /// room's recommended one.
    var bottleSurface: String?
    /// The cap's weight-based count from the screw-on check, when it was used.
    var capCount: Int?
    /// The cap setup was skipped part-way: Home offers to finish it.
    var capSetupUnfinished: Bool?
    /// When onboarding finished: days before it are blank in the week strip.
    var setupCompletedAt: Date?
    var bottlePlacedPhysically: Bool?
    var bottleReminderPending: Bool?
    var bottleSpotSource: BottleSpot.Source?
    /// Home cards that were answered, so they don't come back.
    var dismissedCards: [String]?
    /// "Your routine changed. Check your bottle's spot?"
    var spotNeedsCheck: Bool?
    /// The activity whose removal left the bottle where it was.
    var removedSpotAnchor: String?
    var refillSnoozedUntil: Date?
    /// How refills happen and where: set in onboarding, Home or Settings.
    var refill: RefillPlan?
    /// "Not now" on the Level 2 offer. After two, it offers "Don't ask again".
    var contactOfferDeclines: Int?
    var contactOfferNeverAgain: Bool?
    /// The missed stretch whose sheet was already answered (its first day).
    var missedSheetAnsweredFor: Date?
    /// How many days it had run to by then. One answered miss must not hide the
    /// offer, or the warning, that comes with the second.
    var missedSheetAnsweredCount: Int?
    /// Level 2 with a contact: when the text goes out unless they answer.
    var contactDeadline: Date?
    /// Set after morning ⇄ night until the old pins are confirmed: "From your morning routine".
    var stalePinNote: String?
    /// Away reminders are on. The location itself is faked in this build.
    var homeLocationSet: Bool?
    /// A dose change restarts the treatment phase at Starting.
    var lastDoseChangeDate: Date?
    var prescriber: PrescriberContact?
    /// Home's Check-in tile turns orange after a dose, unless this is true.
    var checkInRemindersOff: Bool?
    /// The check-in shows only the mood slider; symptoms and the note wait behind a link.
    var lowEnergyCheckIn: Bool?
    /// Optional, from Settings → Support: "Under 25", "25 or over".
    var ageRange: String?
    /// The week whose "This week" card was dismissed.
    var dismissedWeekCard: Int?
    /// Milestones that have been shown once already.
    var shownMilestones: [String]?
    /// The phase Home last opened in, so the chip can pulse on a change.
    var lastSeenPhase: String?
    /// Whether the person's own notes go into the prescriber summary.
    /// Settings → Dose → Reminder. `nil` means the defaults.
    var reminderSettings: ReminderSettings?

    /// How many activities come before the dose, or `nil` until it is placed.
    var dosePosition: Int? {
        guard let index = routine.firstIndex(where: { $0.isDose }) else { return nil }
        return routine[..<index].filter { !$0.isDose }.count
    }

    var activities: [RoutineEntry] { routine.filter { !$0.isDose } }
    var hasEnoughActivities: Bool { activities.count >= Self.activityLimits.lowerBound }
    var canAddActivity: Bool { activities.count < Self.activityLimits.upperBound }

    /// The rooms offered for an activity: the space type's, then the person's own.
    var rooms: [SpaceRoom] { (spaceType ?? .apartment).rooms + customRooms }

    func roomName(_ id: String) -> String {
        rooms.first { $0.id == id }?.name ?? "Other room"
    }

    /// "Started today", "Started about 3 weeks ago"
    func startedText(now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let start = treatmentStartDate else { return "Start date not set" }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: now)
        ).day ?? 0
        switch days {
        case ..<1: return "Started today"
        case 1: return "Started yesterday"
        case 2..<7: return "Started \(days) days ago"
        case 7..<14: return "Started about a week ago"
        case 14..<60: return "Started about \(days / 7) weeks ago"
        default: return "Started about \(days / 30) months ago"
        }
    }

    /// "Morning · 1 tablet"
    var scheduleText: String {
        let count = (medication.form ?? .tablet).count(medication.pillsPerDose)
        guard let timeOfDay else { return count }
        return "\(timeOfDay == .night ? "Night" : "Morning") · \(count)"
    }
}
