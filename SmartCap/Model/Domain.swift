import Foundation

enum RoomKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case bedroom, bathroom, kitchen, livingRoom, other
    // A house's extra rooms, and a dorm's.
    case office, entryway, dormRoom, commonArea, kitchenette

    var id: String { rawValue }

    /// "Bedroom", "Living room"
    var name: String {
        switch self {
        case .bedroom: "Bedroom"
        case .bathroom: "Bathroom"
        case .kitchen: "Kitchen"
        case .livingRoom: "Living room"
        case .other: "Other"
        case .office: "Office"
        case .entryway: "Entryway"
        case .dormRoom: "Dorm room"
        case .commonArea: "Common area"
        case .kitchenette: "Kitchenette"
        }
    }

    /// "the bedroom", for use mid-sentence.
    var phrase: String {
        self == .other ? "another room" : "the \(name.lowercased())"
    }

    /// "your bedroom", for use mid-sentence.
    var possessivePhrase: String {
        self == .other ? "another room" : "your \(name.lowercased())"
    }

    /// The heading for a group of activities. Activities with no room are "Unassigned".
    var groupTitle: String {
        self == .other ? "Unassigned" : name
    }

    /// The rooms an activity can be given, in the order they are offered.
    static let assignable: [RoomKind] = [.bedroom, .bathroom, .kitchen, .livingRoom]

    /// The room an activity most likely happens in, going by its name alone.
    /// Anything that doesn't match comes back as `.other`, which reads as "Unassigned".
    static func suggested(forActivityNamed name: String) -> RoomKind {
        let text = name.lowercased()
        let words = Set(text.split { !$0.isLetter }.map(String.init))

        // Checked in order, so "wash the dishes" is the kitchen and "wash up" the bathroom.
        let rules: [(room: RoomKind, words: Set<String>, phrases: [String])] = [
            (.kitchen,
             ["breakfast", "coffee", "tea", "cook", "cooking", "lunch", "dinner", "supper", "snack",
              "eat", "eating", "meal", "dishes", "dishwasher", "kettle", "toast", "cereal", "smoothie",
              "kitchen", "fridge", "bake", "baking"],
             ["make food", "feed the"]),
            (.bathroom,
             ["teeth", "brush", "brushing", "floss", "shower", "showering", "bath", "bathe", "wash",
              "washing", "shave", "shaving", "toilet", "restroom", "bathroom", "skincare", "makeup",
              "mouthwash", "contacts", "moisturise", "moisturize"],
             ["skin care", "wash up", "do my hair"]),
            (.bedroom,
             ["wake", "waking", "bed", "bedtime", "sleep", "sleeping", "nap", "alarm", "dressed",
              "dress", "dressing", "clothes", "pajamas", "pyjamas", "bedroom"],
             ["get up", "lie down"]),
            (.livingRoom,
             ["tv", "television", "relax", "relaxing", "couch", "sofa", "read", "reading", "movie",
              "netflix", "game", "gaming", "music", "break", "unwind", "lounge", "meditate", "yoga"],
             ["wind down", "living room", "watch a show"]),
        ]

        for rule in rules {
            if !rule.words.isDisjoint(with: words) || rule.phrases.contains(where: text.contains) {
                return rule.room
            }
        }
        return .other
    }
}

enum DoseTime: String, Codable, CaseIterable, Sendable, Identifiable {
    case morning, midday, evening

    var id: String { rawValue }

    var name: String {
        switch self {
        case .morning: "Morning"
        case .midday: "Midday"
        case .evening: "Evening"
        }
    }

    /// "morning", for use mid-sentence.
    var noun: String { name.lowercased() }
}

/// A suggested activity for the "Add an activity" menu.
struct ActivityPreset: Hashable, Sendable, Identifiable {
    var name: String
    var room: RoomKind

    var id: String { name }
    var label: String { "\(name) · \(room.name)" }
}

extension DoseTime {
    var presets: [ActivityPreset] {
        switch self {
        case .morning:
            [
                ActivityPreset(name: "Wake up", room: .bedroom),
                ActivityPreset(name: "Brush teeth", room: .bathroom),
                ActivityPreset(name: "Shower", room: .bathroom),
                ActivityPreset(name: "Coffee", room: .kitchen),
                ActivityPreset(name: "Breakfast", room: .kitchen),
                ActivityPreset(name: "Get dressed", room: .bedroom),
            ]
        case .midday:
            [
                ActivityPreset(name: "Lunch", room: .kitchen),
                ActivityPreset(name: "Snack", room: .kitchen),
                ActivityPreset(name: "Break", room: .livingRoom),
            ]
        case .evening:
            [
                ActivityPreset(name: "Dinner", room: .kitchen),
                ActivityPreset(name: "Wash up", room: .bathroom),
                ActivityPreset(name: "Wind down", room: .livingRoom),
                ActivityPreset(name: "Brush teeth", room: .bathroom),
                ActivityPreset(name: "Go to bed", room: .bedroom),
            ]
        }
    }

    /// The routine shown before the person has edited anything.
    func defaultRoutine() -> [RoutineItem] {
        switch self {
        case .morning:
            RoutineItem.seed()
        case .midday:
            [
                .activity("Lunch", .kitchen),
                .dose(),
                .activity("Snack", .kitchen),
                .activity("Break", .livingRoom),
            ]
        case .evening:
            [
                .activity("Dinner", .kitchen),
                .dose(),
                .activity("Wind down", .livingRoom),
                .activity("Brush teeth", .bathroom),
                .activity("Go to bed", .bedroom),
            ]
        }
    }
}

struct Medication: Codable, Hashable, Sendable, Identifiable {
    var id: String
    var name: String
    var brand: String?
    /// "50 mg". Only the prototype's default medication has one.
    var strength: String?

    /// "Sertraline 50 mg"
    var nameWithStrength: String {
        let known = strength ?? Medication.all.first { $0.id == id }?.strength
        return known.map { "\(name) \($0)" } ?? name
    }

    var label: String {
        brand.map { "\(name) (\($0))" } ?? name
    }

    static let sertraline = Medication(id: "sertraline", name: "Sertraline", brand: "Zoloft", strength: "50 mg")

    static let all: [Medication] = [
        .sertraline,
        Medication(id: "escitalopram", name: "Escitalopram", brand: "Lexapro"),
        Medication(id: "fluoxetine", name: "Fluoxetine", brand: "Prozac"),
        Medication(id: "citalopram", name: "Citalopram", brand: "Celexa"),
        Medication(id: "paroxetine", name: "Paroxetine", brand: "Paxil"),
        Medication(id: "fluvoxamine", name: "Fluvoxamine", brand: "Luvox"),
        Medication(id: "other", name: "Other", brand: nil),
    ]
}

/// One row in the routine: an activity in a room, or the dose itself.
struct RoutineItem: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var room: RoomKind
    var isDose: Bool

    static func activity(_ name: String, _ room: RoomKind) -> RoutineItem {
        RoutineItem(id: UUID(), name: name, room: room, isDose: false)
    }

    static func dose() -> RoutineItem {
        RoutineItem(id: UUID(), name: "Your dose", room: .other, isDose: true)
    }

    /// The activity as it reads after "you": "have coffee", "brush your teeth".
    var verbPhrase: String {
        switch name.lowercased() {
        case "coffee": "have coffee"
        case "breakfast": "have breakfast"
        case "lunch": "have lunch"
        case "dinner": "have dinner"
        case "snack": "have a snack"
        case "break": "take a break"
        case "brush teeth": "brush your teeth"
        default: name.lowercased()
        }
    }

    /// The default story: coffee at the kitchen table comes right before the dose.
    static func seed() -> [RoutineItem] {
        [
            .activity("Wake up", .bedroom),
            .activity("Brush teeth", .bathroom),
            .activity("Coffee", .kitchen),
            .dose(),
            .activity("Breakfast", .kitchen),
        ]
    }

    /// Dose right after brushing teeth, to exercise the humidity fallback.
    static func alternative() -> [RoutineItem] {
        [
            .activity("Wake up", .bedroom),
            .activity("Coffee", .kitchen),
            .activity("Brush teeth", .bathroom),
            .dose(),
            .activity("Get dressed", .bedroom),
        ]
    }
}

/// The activities that happen in one room, for the room's tag in the 3D space.
struct RoutineGroup: Equatable, Sendable, Identifiable {
    var room: RoomKind
    var items: [RoutineItem]

    var id: String { room.rawValue }

    /// "2 routines · Bedroom"
    var summary: String {
        "\(items.count) \(items.count == 1 ? "routine" : "routines") · \(room.groupTitle)"
    }
}
