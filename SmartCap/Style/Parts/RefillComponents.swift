import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Refill/RefillSetupScreens.swift
struct PharmacyRow: View {
    let pharmacy: Pharmacy
    var isChosen = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: BrandSpace.tight) {
                        Text(pharmacy.name).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                        if pharmacy.connects { SmallTag(title: "Connects", symbol: "link") }
                        if isChosen { SmallTag(title: "Yours", symbol: "checkmark") }
                    }
                    Text(pharmacy.street).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.ink)
                    OpenText(text: pharmacy.openText)
                }
                Spacer(minLength: BrandSpace.tight)
                Text(pharmacy.distanceText).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                HL.chevronRight.view(size: 16).foregroundStyle(DS.Colour.ink)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, BrandSpace.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityIdentifier("pharmacy.row.\(pharmacy.id)")
    }
}

// From Screens/Refill/RefillSetupScreens.swift
/// "Open until 10 PM" with "Open" in purple, as GoodRx colours it.
struct OpenText: View {
    let text: String

    var body: some View {
        let rest = text.hasPrefix("Open") ? String(text.dropFirst(4)) : text
        (Text(text.hasPrefix("Open") ? "Open" : "").foregroundStyle(BrandColor.accentDeep)
            + Text(rest).foregroundStyle(DS.Colour.inkSecondary))
            .achooTypography(BrandType.metadata)
    }
}

// From Screens/Refill/RefillSheets.swift
/// Dott's answer rows: a line icon, the answer, a chevron and a hairline.
struct ListRow: View {
    let title: String
    let symbol: String
    var identifier: String?
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: BrandSpace.small) {
                    Image(systemName: symbol)
                        .font(.system(size: 16))
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    Text(title).achooTypography(BrandType.body)
                    Spacer()
                    HL.chevronRight.view(size: 16)
                }
                .frame(minHeight: 56)
                Rectangle().fill(DS.Colour.line).frame(height: 1)
            }
            .foregroundStyle(DS.Colour.ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityIdentifier(identifier ?? "row.\(title)")
    }
}

// From Screens/Refill/SupplyScreen.swift
/// The Supply screen's heading: the count in black, then what to do in
/// purple when it needs you; the days it lasts; the segmented bar.
/// The state gallery uses it too.
struct SupplyHeading: View {
    let pillsLeft: Int
    let status: SupplyStatus
    let daysLeft: Int
    let capacity: Int

    var body: some View {
        let count = pillsLeft == 1 ? "1 pill left" : "\(pillsLeft) pills left"
        let action = RefillCopy.supplyHeading(status)
        let detail: String? = pillsLeft == 0 ? nil : (daysLeft == 1 ? "About 1 day" : "About \(daysLeft) days")
        // A state change: the count in black, then what to do in purple.
        let title: Text = if let action {
            Text(count + " ").foregroundStyle(DS.Colour.ink) + Text(action).foregroundStyle(BrandColor.accent)
        } else {
            Text(count).foregroundStyle(DS.Colour.ink)
        }

        VStack(alignment: .leading, spacing: BrandSpace.micro) {
            title
                .achooTypography(BrandType.onboardingTitle)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            SupplyBar(pillsLeft: pillsLeft, capacity: capacity, gap: 3)
                .frame(height: 28)
                .padding(.top, BrandSpace.medium)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
