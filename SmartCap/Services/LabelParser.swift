import Foundation

/// What a pharmacy label says, as far as we could read it.
struct LabelMatch: Equatable, Sendable {
    var medication: CatalogMedication
    var strengthMg: Double?
    var quantity: Int?
    var form: MedicationForm?

    /// The name was read, but the strength or the count wasn't.
    var isPartial: Bool { strengthMg == nil || quantity == nil }

    /// "Sertraline 50 mg · 30 tablets"
    var summary: String {
        var parts = [medication.name]
        if let strengthMg { parts[0] += " " + MedicationCatalog.strengthText(strengthMg) }
        if let quantity {
            let form = form ?? medication.forms.first ?? .tablet
            parts.append(form.count(quantity))
        }
        return parts.joined(separator: " · ")
    }
}

/// Reads recognised label text. Nothing is stored: text comes in, a match goes out.
enum LabelParser {
    static func parse(_ text: String) -> LabelMatch? {
        let lower = text.lowercased()
        guard let medication = MedicationCatalog.all.first(where: {
            lower.contains($0.name.lowercased()) || lower.contains($0.brand.lowercased())
        }) else { return nil }

        var form: MedicationForm?
        if lower.contains("capsule") || lower.range(of: #"\bcaps?\b"#, options: .regularExpression) != nil {
            form = .capsule
        } else if lower.contains("tablet") || lower.range(of: #"\btabs?\b"#, options: .regularExpression) != nil {
            form = .tablet
        }
        if let found = form, medication.strengths[found] == nil { form = nil }
        if form == nil, medication.forms.count == 1 { form = medication.forms[0] }

        return LabelMatch(
            medication: medication,
            strengthMg: firstNumber(in: lower, pattern: #"(\d+(?:\.\d+)?)\s*mg\b"#),
            quantity: firstNumber(in: lower, pattern: #"(?:qty|quantity)\s*[:.#]?\s*(\d{1,3})\b"#).map(Int.init)
                ?? firstNumber(in: lower, pattern: #"#\s*(\d{1,3})\b"#).map(Int.init),
            form: form
        )
    }

    private static func firstNumber(in text: String, pattern: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return Double(text[range])
    }
}
