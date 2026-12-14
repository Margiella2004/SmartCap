import AchooDesignSystem
import SwiftUI

/// A section heading in the display face, with an optional underlined link on the right.
struct HomeSectionHeader: View {
    let title: String
    var linkTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            AchooText(title, BrandType.section)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: BrandSpace.small)
            if let linkTitle, let action {
                Button(action: action) {
                    Text(linkTitle)
                        .achooTypography(BrandType.action)
                        .underline()
                        .foregroundStyle(DS.Colour.ink)
                        .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// The bottle in a rounded square, as used beside the medication's name.
struct BottleIcon: View {
    var size: CGFloat = 44

    var body: some View {
        BottleGlyph()
            .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .background(BrandColor.successSurface, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A card that acts as one row: it darkens slightly while pressed.
struct RowCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, BrandSpace.appointmentInset)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                configuration.isPressed ? BrandColor.quiet : BrandColor.card,
                in: RoundedRectangle(cornerRadius: BrandRadius.card)
            )
            .overlay { RoundedRectangle(cornerRadius: BrandRadius.card).strokeBorder(BrandColor.cardBorder) }
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card))
    }
}

/// "Sertraline 50 mg · Morning", with the count and the cap's state on the right.
struct MedicationRow: View {
    let name: String
    let timeOfDay: String
    let pillsLeft: Int
    let capStatus: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                BottleIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(timeOfDay).secondaryStyle()
                }
                Spacer(minLength: BrandSpace.tight)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(pillsLeft) left")
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(DS.Colour.ink)
                        .contentTransition(.numericText(countsDown: true))
                    Text(capStatus).captionStyle()
                }
                .lineLimit(1)
                .fixedSize()
            }
            .padding(.vertical, BrandSpace.small)
        }
        .buttonStyle(RowCardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens medication details")
    }
}

/// "Kitchen cap", with where it is, whether it's connected and its battery.
struct CapRow: View {
    let name: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    AchooText(name, BrandType.fieldValue)
                    Text(detail).secondaryStyle()
                }
                Spacer(minLength: BrandSpace.tight)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colour.inkTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, BrandSpace.small)
        }
        .buttonStyle(RowCardButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens cap settings")
    }
}

/// What happened on one earlier day: when the dose was taken, and the mood if
/// the person answered.
struct DaySummaryCard: View {
    let day: Date
    let record: DoseState.DayRecord?
    /// That day's check-in, for what was part of it. Read-only here.
    var entry: MoodEntry?
    /// Tapping the face opens the month of moods.
    var onFace: (() -> Void)?

    var body: some View {
        AchooCard {
            VStack(alignment: .leading, spacing: BrandSpace.small) {
                Text(day, format: .dateTime.weekday(.wide).month(.wide).day())
                    .secondaryStyle()
                AchooText(DoseFormat.summary(record), BrandType.welcome)
                if let value = record?.mood, let mood = Mood(rawValue: value) {
                    Button { onFace?() } label: {
                        HStack(spacing: BrandSpace.compact) {
                            MoodFace(mood: mood)
                                .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                                .frame(width: 36, height: 36)
                                .background(BrandColor.quiet, in: Circle())
                                .accessibilityHidden(true)
                            AchooText(mood.title, BrandType.fieldValue)
                        }
                        .frame(minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onFace == nil)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Mood: \(mood.title)")
                    .accessibilityHint(onFace == nil ? "" : "Opens your mood calendar")
                }
                if let entry, !entry.contributors.isEmpty {
                    FlowLayout(spacing: 6) {
                        ForEach(entry.contributors, id: \.self) { TagChip(title: $0) }
                    }
                }
            }
        }
    }
}
