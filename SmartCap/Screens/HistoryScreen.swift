import AchooDesignSystem
import SwiftUI

/// Every recorded day, newest first, grouped by month.
struct HistoryScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var selected: DoseState.DayRecord?

    private var months: [(title: String, days: [DoseState.DayRecord])] {
        let calendar = Calendar.current
        let sorted = model.dose.state.history.sorted { $0.date > $1.date }
        let groups = Dictionary(grouping: sorted) { record in
            calendar.dateComponents([.year, .month], from: record.date)
        }
        return groups
            .sorted { ($0.value.first?.date ?? .distantPast) > ($1.value.first?.date ?? .distantPast) }
            .map { _, days in
                (days[0].date.formatted(.dateTime.month(.wide).year()), days)
            }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                AchooPageTitle("History")

                if months.isEmpty {
                    Text("Your doses will show up here once you've taken one.")
                        .secondaryStyle()
                        .padding(.top, BrandSpace.medium)
                }

                ForEach(months, id: \.title) { month in
                    AchooText(month.title, BrandType.section)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, DS.Space.sectionGap)
                        .padding(.bottom, BrandSpace.small)
                    SettingsGroup {
                        ForEach(month.days) { record in
                            Button { selected = record } label: { row(record) }
                                .buttonStyle(SettingsRowStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.tight)
            .padding(.bottom, 40)
        }
        .background { AchooBackdrop(.workflow) }
        .foregroundStyle(DS.Colour.ink)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(BrandColor.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .sheet(item: $selected) { record in
            VStack(spacing: BrandSpace.medium) {
                DaySummaryCard(day: record.date, record: record)
                LinkButton("Done") { selected = nil }
            }
            .padding(BrandSpace.page)
            .presentationDetents([.height(300)])
            .presentationCornerRadius(0)
            .presentationBackground(BrandColor.paper)
            .presentationDragIndicator(.visible)
        }
    }

    private func row(_ record: DoseState.DayRecord) -> some View {
        HStack(spacing: BrandSpace.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(record.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .achooTypography(BrandType.fieldValue)
                    .foregroundStyle(DS.Colour.ink)
                Text(DoseFormat.summary(record)).secondaryStyle()
            }
            Spacer(minLength: 0)
            // The mood only ever shows for days the person answered.
            if let value = record.mood, let mood = Mood(rawValue: value) {
                MoodFace(mood: mood)
                    .stroke(DS.Colour.ink, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    .frame(width: 24, height: 24)
                    .background(BrandColor.quiet, in: Circle())
                    .accessibilityLabel("Mood: \(mood.title)")
            }
        }
        .padding(.horizontal, BrandSpace.panel)
        .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
