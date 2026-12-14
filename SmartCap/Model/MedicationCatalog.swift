import Foundation

// Every medication, form and strength the app offers, in one place so a
// pharmacist can check it. // needs pharmacist review

enum MedicationForm: String, Codable, CaseIterable, Sendable {
    case tablet, capsule

    var title: String { self == .tablet ? "Tablet" : "Capsule" }

    /// "1 tablet", "2 capsules"
    func count(_ number: Int) -> String {
        "\(number) \(rawValue)\(number == 1 ? "" : "s")"
    }
}

/// One SSRI the cap supports: its names, the forms the cap can count, and the
/// common strengths of each form, in mg.
struct CatalogMedication: Identifiable, Hashable, Sendable {
    var id: String
    var name: String
    var brand: String
    var strengths: [MedicationForm: [Double]]

    /// The forms that exist, tablets first.
    var forms: [MedicationForm] {
        MedicationForm.allCases.filter { strengths[$0] != nil }
    }
}

enum MedicationCatalog {
    static let all: [CatalogMedication] = [
        CatalogMedication(id: "citalopram", name: "Citalopram", brand: "Celexa",
                          strengths: [.tablet: [10, 20, 40]]),
        CatalogMedication(id: "escitalopram", name: "Escitalopram", brand: "Lexapro",
                          strengths: [.tablet: [5, 10, 20]]),
        CatalogMedication(id: "fluoxetine", name: "Fluoxetine", brand: "Prozac",
                          strengths: [.capsule: [10, 20, 40], .tablet: [10, 20, 60]]),
        CatalogMedication(id: "fluvoxamine", name: "Fluvoxamine", brand: "Luvox",
                          strengths: [.tablet: [25, 50, 100]]),
        CatalogMedication(id: "paroxetine", name: "Paroxetine", brand: "Paxil",
                          strengths: [.tablet: [10, 20, 30, 40]]),
        CatalogMedication(id: "sertraline", name: "Sertraline", brand: "Zoloft",
                          strengths: [.tablet: [25, 50, 100]]),
    ]

    static func medication(_ id: String?) -> CatalogMedication? {
        all.first { $0.id == id }
    }

    /// Matches on the generic or the brand name. An empty search lists all six.
    static func search(_ query: String) -> [CatalogMedication] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return all }
        return all.filter {
            $0.name.localizedCaseInsensitiveContains(term) || $0.brand.localizedCaseInsensitiveContains(term)
        }
    }

    /// "50 mg", "12.5 mg"
    static func strengthText(_ mg: Double) -> String {
        let number = mg == mg.rounded() ? String(Int(mg)) : String(mg)
        return "\(number) mg"
    }
}

/// The medication as the person is setting it up.
struct MedicationDraft: Codable, Equatable, Sendable {
    enum Source: String, Codable, Sendable {
        case typed, label
    }

    enum WatchItem: String, Codable, CaseIterable, Sendable {
        case alcohol, cannabis, otherMeds
    }

    var catalogId: String?
    var form: MedicationForm?
    var strengthMg: Double?
    var pillsPerDose = 1
    var displayName: String?
    var notes: String?
    var watchFor: Set<WatchItem> = []
    var source: Source = .typed

    var catalog: CatalogMedication? { MedicationCatalog.medication(catalogId) }
    /// "Sertraline"
    var name: String? { catalog?.name }
    var brandName: String? { catalog?.brand }

    /// "50 mg"
    var strengthText: String? { strengthMg.map(MedicationCatalog.strengthText) }

    /// "Sertraline 50 mg"
    var nameWithStrength: String? {
        guard let name else { return nil }
        return strengthText.map { "\(name) \($0)" } ?? name
    }

    /// What the lock screen shows when the name is hidden.
    var lockScreenName: String {
        let trimmed = displayName?.trimmingCharacters(in: .whitespaces) ?? ""
        return trimmed.isEmpty ? "Your dose" : trimmed
    }
}
