import AchooDesignSystem
import SwiftUI
import UIKit

/// "Week 3 · Adjusting", under Home's date. Tapping it opens the phase sheet.
struct PhaseChip: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    var onDark = true
    @State private var pulse = false
    @State private var showsSheet = false

    var body: some View {
        let phase = model.treatmentPhase()
        let index = TreatmentPhase.allCases.firstIndex(of: phase) ?? 0

        Button {
            model.log.record("phase_sheet_opened")
            showsSheet = true
        } label: {
            HStack(spacing: 6) {
                if phase != .steady {
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { segment in
                            Rectangle()
                                .fill(segment == index ? DS.Colour.ink : DS.Colour.line)
                                .frame(width: 4, height: 4)
                        }
                    }
                    .accessibilityHidden(true)
                }
                Text(text).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.ink)
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
            .frame(minHeight: BrandSize.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .scaleEffect(pulse ? 1.06 : 1)
        .accessibilityHint("Shows where you are in treatment")
        .sheet(isPresented: $showsSheet) { PhaseSheet().environment(model) }
        .onAppear {
            guard model.phaseJustChanged(), !reduceMotion else { return }
            withAnimation(DS.Motion.springStandard.repeatCount(2, autoreverses: true)) { pulse = true }
            Task { @MainActor in
                do { try await Task.sleep(for: .seconds(0.9)) } catch { return }
                withAnimation(DS.Motion.springStandard) { pulse = false }
            }
        }
    }
}

/// "Where you are": the three phases, today's place in them, and the start date.
struct PhaseSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position: CGFloat = 0
    @State private var isChangingDate = false
    @State private var showsNothing = false
    @State private var showsSummary = false

    var body: some View {
        let week = model.treatmentWeek()
        // Six weeks span the first two thirds; Steady is the last third.
        let target = min(CGFloat(week) / 9, 1) * 0.92 + 0.04

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BrandSpace.medium) {
                    AchooText("Where you are", BrandType.sheet, color: DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)

                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(DS.Colour.line).frame(height: 4)
                            Circle().fill(DS.Colour.ink).frame(width: 16, height: 16)
                                .offset(x: proxy.size.width * position - 8)
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .frame(height: 20)
                    .accessibilityLabel("Week \(week), \(model.treatmentPhase().rawValue)")

                    HStack(alignment: .top, spacing: BrandSpace.small) {
                        ForEach(TreatmentPhase.allCases, id: \.self) { phase in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(phase.rawValue.capitalized)
                                    .achooTypography(phase == model.treatmentPhase() ? BrandType.fieldValue : BrandType.body)
                                Text(EducationCopy.phaseLine(phase)).captionStyle()
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    if let start = model.setup.treatmentStartDate {
                        HStack(spacing: 4) {
                            Text("Started taking it: \(start.formatted(.dateTime.month(.wide).day()))").secondaryStyle()
                            Button("Change") { isChangingDate = true }.buttonStyle(LinkButtonStyle())
                        }
                    }
                    if isChangingDate {
                        DatePicker(
                            "Start date",
                            selection: Binding(
                                get: { model.setup.treatmentStartDate ?? Date() },
                                set: {
                                    model.setStartDate($0)
                                    model.saveProgress()
                                }
                            ),
                            in: ...Date(), displayedComponents: .date
                        )
                        .datePickerStyle(.graphical)
                        .tint(DS.Colour.ink)
                    }

                    if model.treatmentPhase() != .steady {
                        QuietLink(title: "Feeling nothing yet?") { showsNothing = true }
                    }
                    QuietLink(title: "Summary for your prescriber") { showsSummary = true }
                }
                .padding(Metrics.margin)
            }
            .background(BrandColor.paper)
            .foregroundStyle(DS.Colour.ink)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .navigationDestination(isPresented: $showsSummary) { PrescriberSummaryScreen() }
        }
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
        .sheet(isPresented: $showsNothing) { FeelingNothingSheet().environment(model) }
        .onAppear {
            if reduceMotion {
                position = target
            } else {
                withAnimation(DS.Motion.springStandard.speed(0.9)) { position = target }
            }
        }
    }
}

/// Home's "This week" card: one short, honest thing about where they are.
struct ThisWeekCardView: View {
    @Environment(OnboardingModel.self) private var model
    let card: WeekCard
    let onSummary: () -> Void

    @State private var showsMore = false
    @State private var action: SupportAction?
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            HStack(alignment: .top) {
                Text(card.title)
                    .achooTypography(BrandType.fieldValue)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { model.dismissWeekCard() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .frame(width: BrandSize.touch, height: BrandSize.touch, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss until next week")
            }
            .padding(.bottom, -18)

            Text(card.body).secondaryStyle().fixedSize(horizontal: false, vertical: true)

            if model.showsYouthSafetyLine() {
                // Always visible in the first weeks for under-25s.
                VStack(alignment: .leading, spacing: 4) {
                    Text(EducationCopy.under25SafetyLine)
                        .achooTypography(BrandType.lead)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Call or text 988") { action = .call(number: "988", name: "988") }
                        .buttonStyle(LinkButtonStyle())
                        .padding(.leading, -16)
                }
                .padding(.top, BrandSpace.tight)
            }

            HStack(spacing: BrandSpace.small) {
                Button("More") {
                    model.log.record("week_card_opened", ["card": card.id])
                    showsMore = true
                }
                .buttonStyle(LinkButtonStyle())
                .padding(.leading, -16)
                if card.linksToSummary {
                    Button("See your summary", action: onSummary).buttonStyle(LinkButtonStyle())
                }
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .cardSurface()
        .offset(x: min(drag, 0))
        .opacity(1 - Double(min(abs(drag), 200)) / 260)
        .gesture(DragGesture(minimumDistance: 20).onChanged { value in
            if abs(value.translation.width) > abs(value.translation.height) { drag = value.translation.width }
        }.onEnded { value in
            if value.translation.width < -110 {
                withAnimation(DS.Motion.springStandard) { model.dismissWeekCard() }
            }
            withAnimation(DS.Motion.springStandard) { drag = 0 }
        })
        .runsSupportActions($action)
        .sheet(isPresented: $showsMore) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: BrandSpace.medium) {
                        AchooText(card.title, BrandType.sheet, color: DS.Colour.ink)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(card.paragraphs, id: \.self) { paragraph in
                            Text(paragraph).achooTypography(BrandType.body).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.margin)
                }
                .background(BrandColor.paper)
                .foregroundStyle(DS.Colour.ink)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Close") { showsMore = false } }
                }
            }
            .preferredColorScheme(.light)
        }
        .onAppear { model.log.record("week_card_shown", ["card": card.id]) }
    }
}

/// "Feeling nothing yet?": honest progress, their own reason, and what to do.
struct FeelingNothingSheet: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var counted = false
    @State private var showsSummary = false

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.ladderNow())
        let start = calendar.startOfDay(for: model.setup.treatmentStartDate ?? today)
        let total = max((calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1, 1)
        let taken = model.dose.state.history.filter { $0.takenAt != nil && $0.date >= start }.count
        let line: [Int?] = (0..<21).reversed().map { back in
            calendar.date(byAdding: .day, value: -back, to: today).flatMap { model.moodEntry(on: $0)?.mood }
        }

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BrandSpace.medium) {
                    AchooText("Feeling nothing yet?", BrandType.hero, color: DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(EducationCopy.feelingNothingBody)
                        .achooTypography(BrandType.body)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: BrandSpace.small) {
                        Text("Week \(model.treatmentWeek())").achooTypography(BrandType.fieldValue)
                        Text("\(counted ? min(taken, total) : 0) of \(counted ? total : 0) doses taken")
                            .achooTypography(BrandType.body)
                            .contentTransition(.numericText())
                        MoodLineChart(values: line, drawDuration: 0.8).frame(height: 70).padding(.top, 6)
                        Text("Your check-ins, last 3 weeks").captionStyle()
                    }
                    .cardSurface()

                    if let reason = model.setup.reason { QuoteCard(text: reason) }

                    AchooText("What you can do", BrandType.section, color: DS.Colour.ink)
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: BrandSpace.small) {
                        ForEach(EducationCopy.whatYouCanDo, id: \.self) { item in
                            IconRow(systemImage: "checkmark", text: item)
                        }
                    }
                }
                .padding(Metrics.margin)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                FooterBar {
                    PrimaryButton("Keep going") {
                        model.log.record("feeling_nothing_keep_going")
                        dismiss()
                    }
                    LinkButton("Message my prescriber") { showsSummary = true }
                }
            }
            .background(BrandColor.paper)
            .foregroundStyle(DS.Colour.ink)
            .navigationDestination(isPresented: $showsSummary) { PrescriberSummaryScreen() }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
        .onAppear {
            model.log.record("feeling_nothing_opened")
            withAnimation(.easeOut(duration: DS.Motion.seconds(0.6))) { counted = true }
        }
    }
}

/// "Your first 6 weeks": one page, made to share with a prescriber. Nothing
/// leaves the phone unless the person taps Share.
struct PrescriberSummaryScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var shareURL: URL?

    var body: some View {
        let data = model.summaryData()
        let includesNotes = model.setup.summaryIncludesNotes == true

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                SummaryPage(data: data, includesNotes: includesNotes, startedText: model.setup.startedText())

                Toggle(isOn: Binding(
                    get: { includesNotes },
                    set: {
                        model.setup.summaryIncludesNotes = $0
                        model.saveProgress()
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Include my notes").achooTypography(BrandType.fieldValue)
                        Text("Off by default. Your reason is never included.").secondaryStyle()
                    }
                }
                .tint(DS.Colour.ink)
                .cardSurface(padding: 16)
            }
            .padding(Metrics.margin)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Share") { share(data, includesNotes: includesNotes) }
                LinkButton("Done") { dismiss() }
            }
        }
        .background(BrandColor.paper)
        .foregroundStyle(DS.Colour.ink)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shareURL) { url in
            ShareSheet(items: [url]).ignoresSafeArea()
        }
        .onAppear { model.log.record("summary_opened") }
    }

    /// Renders the page to a PDF and hands it to the system share sheet.
    private func share(_ data: OnboardingModel.SummaryData, includesNotes: Bool) {
        let page = SummaryPage(data: data, includesNotes: includesNotes, startedText: model.setup.startedText())
            .padding(32)
            .frame(width: 612)
            .background(Color.white)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: page)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SmartCap summary.pdf")
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        model.log.record("summary_shared", ["notes": String(includesNotes)])
        shareURL = url
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// The summary itself: plain enough to read as a PDF or a screenshot.
struct SummaryPage: View {
    let data: OnboardingModel.SummaryData
    let includesNotes: Bool
    let startedText: String

    var body: some View {
        let range = "\(data.start.formatted(.dateTime.month(.abbreviated).day())) – \(data.end.formatted(.dateTime.month(.abbreviated).day().year()))"
        let line = data.weeks.flatMap { week in week.days.map { $0.isFuture ? nil : $0.entry?.mood } }

        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Your first 6 weeks").font(.system(size: 28, weight: .semibold))
                Text(range).font(.system(size: 15)).foregroundStyle(.secondary)
            }

            section("Medication") {
                Text(data.medication)
                Text(startedText).foregroundStyle(.secondary)
                if let change = data.doseChange {
                    Text("Dose changed on \(change.formatted(.dateTime.month(.wide).day()))").foregroundStyle(.secondary)
                }
            }

            section("Doses") {
                Text("\(data.taken) of \(data.expected) taken · \(data.late) late · \(data.missed) missed")
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(data.weeks) { week in
                        HStack(spacing: 4) {
                            Text("W\(week.index)").font(.system(size: 11)).foregroundStyle(.secondary).frame(width: 24, alignment: .leading)
                            ForEach(week.days) { day in
                                dayMark(day)
                            }
                        }
                    }
                }
                Text("Filled: taken. Notched: late. Outlined: missed.").font(.system(size: 11)).foregroundStyle(.secondary)
            }

            section("Mood") {
                MoodLineChart(values: line, drawDuration: 0).frame(height: 80)
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 3) {
                    GridRow {
                        Text("Week")
                        Text("Sleep")
                        Text("Energy")
                        Text("Third")
                    }
                    .foregroundStyle(.secondary)
                    ForEach(data.weeks) { week in
                        GridRow {
                            Text("\(week.index)")
                            Text(number(week.sleep))
                            Text(number(week.energy))
                            Text(number(week.third))
                        }
                    }
                }
                .font(.system(size: 12).monospacedDigit())
                Text("Averages out of 5. The third slider is anxiety, then enjoyment, then feeling flat.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }

            section("Side effects") {
                if data.sideEffects.isEmpty {
                    Text("None logged").foregroundStyle(.secondary)
                } else {
                    ForEach(data.sideEffects, id: \.self) { Text($0) }
                }
            }

            if includesNotes, !data.notes.isEmpty {
                section("Notes") {
                    ForEach(data.notes, id: \.date) { note in
                        Text("\(note.date.formatted(.dateTime.month(.abbreviated).day())): \(note.text)")
                    }
                }
            }

            Text("Made with SmartCap. This is not a medical record.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .font(.system(size: 14))
        .foregroundStyle(.black)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.white, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 17, weight: .semibold))
            content()
        }
    }

    private func number(_ value: Double?) -> String {
        value.map { String(format: "%.1f", $0) } ?? "–"
    }

    @ViewBuilder
    private func dayMark(_ day: OnboardingModel.WeekDay) -> some View {
        let size: CGFloat = 12
        if day.isFuture {
            Circle().fill(Color.black.opacity(0.08)).frame(width: size, height: size)
        } else if day.record?.takenAt != nil {
            Circle().fill(.black).frame(width: size, height: size)
                .overlay(alignment: .topTrailing) {
                    if day.record?.late == true { Circle().fill(.white).frame(width: 4, height: 4) }
                }
        } else if day.record?.missed == true {
            Circle().strokeBorder(.black, lineWidth: 1).frame(width: size, height: size)
        } else {
            Circle().strokeBorder(Color.black.opacity(0.2), lineWidth: 1).frame(width: size, height: size)
        }
    }
}
