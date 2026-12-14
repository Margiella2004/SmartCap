import Foundation

// "Things to watch" (M9). This is not an interaction check; the wording is a
// placeholder. // needs pharmacist review

enum InteractionCopy {
    static let title = "Things to watch"
    static let body = "We can remind you about things that may not mix well with your medication."
    static let footer = "This isn't a full interaction check. Ask your pharmacist about anything else you take."

    static func title(_ item: MedicationDraft.WatchItem) -> String {
        switch item {
        case .alcohol: "Alcohol"
        case .cannabis: "Cannabis"
        case .otherMeds: "Other medicines and supplements"
        }
    }

    /// Shown under a row all the time.
    static func helper(_ item: MedicationDraft.WatchItem) -> String? {
        switch item {
        case .otherMeds: "Like St John's wort or some migraine and pain medicines."
        default: nil
        }
    }

    /// Shown under a row once it is turned on.
    static func whenOn(_ item: MedicationDraft.WatchItem) -> String {
        switch item {
        case .alcohol: "We'll add a note about alcohol to your weekly tips."
        case .cannabis: "We'll add a note about cannabis to your weekly tips."
        case .otherMeds: "We'll add a note about other medicines to your weekly tips."
        }
    }
}
