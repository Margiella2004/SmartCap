import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Mood/MoodCheckIn.swift
struct MoodTile: View {
    let value: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                MoodFaceShape(value: Double(value), drawsOutline: false)
                    .stroke(isSelected ? BrandColor.onBrand : MoodPalette.color(value),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .padding(12)
                    .frame(width: 54, height: 54)
                    // The calendar's colours: faded until picked, then solid.
                    .background(isSelected ? MoodPalette.color(value) : MoodPalette.faded(value),
                                in: RoundedRectangle(cornerRadius: BrandRadius.tile, style: .continuous))
                    .scaleEffect(isSelected ? 1.06 : 1)
                Text(MoodWords.mood[value - 1])
                    .achooTypography(BrandType.footnote)
                    .foregroundStyle(isSelected ? DS.Colour.ink : DS.Colour.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(.spring(response: 0.3, dampingFraction: 1), value: isSelected)
        .accessibilityLabel(MoodWords.mood[value - 1])
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// From Screens/Mood/MoodCheckIn.swift
/// A symptom that taps through mild (outlined) and strong (filled). The word
/// is always written out, so the state never rests on colour alone.
/// A symptom chip: tap to pick it, tap again to take it off. How strong it
/// was is set on the slider that appears under the chips.
struct SymptomChip: View {
    let name: String
    let severity: MoodEntry.Severity?
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous)
        let picked = severity != nil
        Button(action: action) {
            Text(name).achooTypography(BrandType.chip)
                .padding(.horizontal, 11)
                .frame(minHeight: 42)
                .foregroundStyle(picked ? BrandColor.accentDeep : DS.Colour.ink)
                .background(picked ? BrandColor.accentWash : BrandColor.quiet, in: shape)
                .overlay { shape.strokeBorder(picked ? BrandColor.accentSoft : Color.clear, lineWidth: 1.5) }
                .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle())
        .animation(DS.Motion.fadeQuick, value: severity)
        .accessibilityLabel(name)
        .accessibilityValue(severity.map { SymptomLevelRow.word($0) } ?? "Not noticed")
        .accessibilityHint(picked ? "Tap to remove" : "Tap to add")
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

// From Screens/Mood/MoodCheckIn.swift
/// A symptom's strength slider: Mild, Moderate, Strong; for a symptom being
/// followed, a None stop at the left end too ("didn't notice it today").
struct SymptomLevelRow: View {
    let name: String
    var detail: String?
    var includesNone = false
    @Binding var severity: MoodEntry.Severity?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragFraction: Double?

    private let knob: CGFloat = 28

    private var levels: [MoodEntry.Severity?] {
        (includesNone ? [nil] : []) + [.mild, .moderate, .strong]
    }
    private var last: Int { levels.count - 1 }

    static func word(_ severity: MoodEntry.Severity?) -> String {
        switch severity {
        case nil: "None"
        case .mild: "Mild"
        case .moderate: "Moderate"
        case .strong: "Strong"
        }
    }

    private var index: Int { levels.firstIndex(of: severity) ?? 0 }
    private var fraction: Double { dragFraction ?? Double(index) / Double(last) }
    private var isNone: Bool { severity == nil && dragFraction.map { $0 * Double(last) < 0.5 } ?? true }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: BrandSpace.tight) {
                Text(name).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                if let detail {
                    Text(detail).achooTypography(BrandType.footnote).foregroundStyle(DS.Colour.inkTertiary)
                }
                Spacer(minLength: BrandSpace.tight)
                Text(Self.word(severity))
                    .achooTypography(BrandType.medium)
                    .foregroundStyle(severity == nil ? DS.Colour.inkSecondary : BrandColor.accentDeep)
                    .contentTransition(.opacity)
            }

            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(BrandColor.track).frame(height: 8)
                    Capsule().fill(BrandColor.accent)
                        .frame(width: knob / 2 + travel * fraction + 4, height: 8)
                        .opacity(isNone ? 0 : 1)
                    // A dot at each stop.
                    HStack(spacing: 0) {
                        ForEach(0...last, id: \.self) { stop in
                            Circle()
                                .fill(Double(stop) / Double(last) <= fraction && !isNone
                                      ? BrandColor.onBrand.opacity(0.8) : BrandColor.controlBorder)
                                .frame(width: 4, height: 4)
                            if stop < last { Spacer(minLength: 0) }
                        }
                    }
                    .padding(.horizontal, knob / 2 - 2)
                    Circle()
                        .fill(BrandColor.card)
                        .overlay { Circle().strokeBorder(isNone ? BrandColor.controlBorder : BrandColor.accent, lineWidth: 3) }
                        .frame(width: knob, height: knob)
                        .shadow(color: BrandColor.accentDeep.opacity(0.15), radius: 4, y: 2)
                        .offset(x: travel * fraction)
                }
                .frame(height: knob)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let next = min(max((value.location.x - knob / 2) / travel, 0), 1)
                            let before = Int((fraction * Double(last)).rounded())
                            dragFraction = next
                            if Int((next * Double(last)).rounded()) != before { Haptics.play(.sliderStop) }
                        }
                        .onEnded { _ in
                            let stop = Int(((dragFraction ?? fraction) * Double(last)).rounded())
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springSnappy) {
                                dragFraction = nil
                                severity = levels[stop]
                            }
                        }
                )
            }
            .frame(height: knob)

            // Each word under its dot; the end words line up with the edges.
            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                ZStack(alignment: .topLeading) {
                    ForEach(0...last, id: \.self) { stop in
                        Text(Self.word(levels[stop]))
                            .fixedSize()
                            .alignmentGuide(.leading) { size in
                                if stop == 0 { return 0 }
                                if stop == last { return size.width - proxy.size.width }
                                return size.width / 2 - (knob / 2 + travel * Double(stop) / Double(last))
                            }
                    }
                }
            }
            .frame(height: 18)
            .achooTypography(BrandType.footnote)
            .foregroundStyle(DS.Colour.inkSecondary)
        }
        .padding(.vertical, BrandSpace.medium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), how strong")
        .accessibilityValue(Self.word(severity))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: severity = levels[min(index + 1, last)]
            case .decrement: severity = levels[max(index - 1, 0)]
            @unknown default: break
            }
        }
    }
}

// From Screens/CheckInScreen.swift
/// A five-stop slider: continuous while dragging, snapping to a stop on release.
struct FiveStopSlider: View {
    /// 1…5 once set; `nil` until the person touches it.
    @Binding var value: Int?
    /// The knob's position while it is dragged, 1…5.
    var onDrag: (Double) -> Void = { _ in }
    let words: [String]
    let lowLabel: String
    let highLabel: String
    let label: String

    @State private var drag: Double?
    @State private var lastStop: Int?

    private let knob: CGFloat = 28

    var body: some View {
        let position = drag ?? Double(value ?? 3)
        let isSet = value != nil || drag != nil

        VStack(spacing: 6) {
            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                let x = travel * CGFloat((position - 1) / 4)
                ZStack(alignment: .leading) {
                    Rectangle().fill(DS.Colour.line).frame(height: 4).padding(.horizontal, knob / 2)
                    Rectangle().fill(DS.Colour.ink)
                        .frame(width: isSet ? x : 0, height: 4)
                        .padding(.leading, knob / 2)
                    ForEach(0..<5, id: \.self) { stop in
                        Circle()
                            .fill(isSet && Double(stop + 1) <= position ? DS.Colour.ink : DS.Colour.line)
                            .frame(width: 10, height: 10)
                            .offset(x: travel * CGFloat(stop) / 4 + knob / 2 - 5)
                    }
                    Circle()
                        .fill(DS.Colour.ink)
                        .overlay { Circle().strokeBorder(DS.Colour.inverse, lineWidth: 3) }
                        .frame(width: knob, height: knob)
                        .opacity(isSet ? 1 : 0.3)
                        .offset(x: x)
                }
                .frame(height: BrandSize.touch)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            let fraction = min(max((gesture.location.x - knob / 2) / travel, 0), 1)
                            let next = 1 + Double(fraction) * 4
                            drag = next
                            onDrag(next)
                            let stop = Int(next.rounded())
                            if stop != lastStop {
                                if lastStop != nil { Haptics.play(.sliderStop) }
                                lastStop = stop
                            }
                        }
                        .onEnded { _ in
                            let stop = Int((drag ?? 3).rounded())
                            withAnimation(DS.Motion.springSnappy) {
                                value = stop
                                drag = nil
                            }
                            onDrag(Double(stop))
                            lastStop = nil
                        }
                )
            }
            .frame(height: BrandSize.touch)

            HStack {
                Text(lowLabel).captionStyle()
                Spacer()
                Text(highLabel).captionStyle()
            }
        }
        .animation(DS.Motion.springSnappy, value: isSet)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(MoodWords.word(words, value) ?? "Not set")
        .accessibilityAdjustableAction { direction in
            let current = value ?? 3
            value = direction == .increment ? min(current + 1, 5) : max(current - 1, 1)
            onDrag(Double(value ?? 3))
        }
    }
}

// From Screens/Mood/JournalScreen.swift
/// One day in the logs sheet: the weekday in the left column, the mood tile
/// on a dashed purple line, the date, mood and time, then the symptoms in a
/// dashed box and the note behind a purple "Notes" bar.
struct LogRow: View {
    let day: OnboardingModel.WeekDay
    let canAdd: Bool
    let isLast: Bool
    /// The day in the row below: the dotted line fades into its colour.
    var next: OnboardingModel.WeekDay?
    let open: () -> Void
    let add: () -> Void

    @State private var showsNote = false

    private static let column: CGFloat = 36
    private static let tile: CGFloat = 54

    var body: some View {
        let entry = day.entry
        let symptoms = (entry?.sideEffects ?? [:]).sorted { $0.key < $1.key }
        let note = entry?.note.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }

        HStack(alignment: .top, spacing: 0) {
            Text(day.date.formatted(.dateTime.weekday(.abbreviated)))
                .achooTypography(BrandType.footnote)
                .foregroundStyle(DS.Colour.inkSecondary)
                .frame(width: Self.column, alignment: .leading)
                .padding(.top, 20)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Button(action: entry == nil && canAdd ? add : open) {
                    HStack(alignment: .center, spacing: 10) {
                        tile(entry)
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(dateText)
                                    .achooTypography(BrandType.lead)
                                    .foregroundStyle(DS.Colour.inkSecondary)
                                Spacer(minLength: BrandSpace.tight)
                                if let time = timeText {
                                    Text(time)
                                        .achooTypography(BrandType.lead)
                                        .foregroundStyle(DS.Colour.inkSecondary)
                                }
                            }
                            Text(entry.map { MoodWords.mood[$0.mood - 1] } ?? (canAdd ? "Add check-in" : "No check-in"))
                                .achooTypography(BrandType.routineTitle)
                                .foregroundStyle(entry == nil && !canAdd ? DS.Colour.inkTertiary : DS.Colour.ink)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(SettingsRowStyle())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(day.isToday ? "journal.today" : "journal.day")

                if !symptoms.isEmpty || note != nil {
                    VStack(alignment: .leading, spacing: 13) {
                        if !symptoms.isEmpty { symptomBox(symptoms) }
                        if let note { notes(note) }
                    }
                    .padding(.leading, Self.tile + 10)
                    .padding(.top, 13)
                }
            }
            .padding(.trailing, 19)
            .padding(.bottom, isLast ? 0 : 40)
            .background(alignment: .topLeading) {
                if !isLast {
                    DashedLine()
                        .stroke(
                            LinearGradient(
                                colors: [Self.lineColour(day), Self.lineColour(next ?? day)],
                                startPoint: .top, endPoint: .bottom
                            ),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [5.8, 4])
                        )
                        .frame(width: 3)
                        .padding(.top, Self.tile)
                        .offset(x: Self.tile / 2 - 1.5)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.leading, BrandSpace.medium)
    }

    private var dateText: String {
        // The weekday is already in the left column.
        day.isToday ? "Today" : DoseFormat.monthDay(day.date)
    }

    private var timeText: String? {
        day.record?.takenAt.map { DoseFormat.time($0).lowercased() }
    }

    /// A day's colour on the dotted line: its mood's, or grey with no check-in.
    private static func lineColour(_ day: OnboardingModel.WeekDay) -> Color {
        day.entry.map { MoodPalette.color($0.mood) } ?? BrandColor.unvisited
    }

    @ViewBuilder private func tile(_ entry: MoodEntry?) -> some View {
        Group {
            if let entry {
                // The mood's own colour: full with the dose taken that day,
                // faded for a mood on its own (purple is the dose's colour).
                let taken = day.record?.takenAt != nil
                MoodFaceShape(value: Double(entry.mood), drawsOutline: false)
                    .stroke(taken ? BrandColor.onBrand : MoodPalette.color(entry.mood),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .padding(13)
                    .background(taken ? MoodPalette.color(entry.mood) : MoodPalette.faded(entry.mood),
                                in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            } else {
                HL.plus.view(size: 18).opacity(canAdd ? 1 : 0)
                    .foregroundStyle(BrandColor.accentDeep)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(BrandColor.accentWash, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
        }
        .frame(width: Self.tile, height: Self.tile)
    }

    private func symptomBox(_ symptoms: [(key: String, value: MoodEntry.Severity)]) -> some View {
        VStack(spacing: 10) {
            Text("Symptoms")
                .achooTypography(BrandType.lead)
                .foregroundStyle(DS.Colour.inkSecondary)
            FlowLayout(spacing: 6) {
                ForEach(symptoms, id: \.key) { name, severity in
                    Text(severity == .mild ? name : "\(name) · \(severity.rawValue)")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.ink)
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 9)
        .padding(.horizontal, 8)
        .padding(.bottom, 9)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: BrandRadius.field, style: .continuous)
                .strokeBorder(DS.Colour.inkTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .accessibilityElement(children: .combine)
    }

    private func notes(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(DS.Motion.springStandard) { showsNote.toggle() }
            } label: {
                HStack(spacing: 16) {
                    Image(systemName: "sun.horizon")
                        .font(.system(size: 17))
                    Text("Notes").achooTypography(BrandType.fieldValue)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .rotationEffect(.degrees(showsNote ? 180 : 0))
                }
                .foregroundStyle(DS.Colour.ink)
                .padding(.horizontal, 16)
                .frame(height: 38)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showsNote ? "Shown" : "Hidden")

            if showsNote {
                Text(note)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
        // Grey like the symptom chips: purple belongs to the dose.
        // #EBEBEB: a tad darker than the chips, so the bar reads as a button.
        .background(Color(white: 235 / 255), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// From Screens/Mood/JournalScreen.swift
/// One tall rounded bar per day. A day with a check-in fills from its mood
/// down, its face at the top: blue for a good day, lavender otherwise, purple
/// for today. A day without one is a full grey bar.
struct WeekBars: View {
    let days: [OnboardingModel.WeekDay]
    /// Tapping a past day's bar scrolls to its log.
    var onTap: (Date) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: 3) {
                    GeometryReader { proxy in
                        let mood = day.isFuture ? nil : day.entry?.mood
                        let fraction = mood.map { 0.55 + 0.45 * Double($0 - 1) / 4 } ?? 1
                        let height = proxy.size.height * (grown || mood == nil ? fraction : 0)
                        let good = (mood ?? 0) >= 4
                        ZStack(alignment: .bottom) {
                            if let mood {
                                Capsule()
                                    .fill(day.isToday ? BrandColor.accent : good ? BrandColor.moodGood : BrandColor.moodQuiet)
                                    .frame(height: max(height, proxy.size.width))
                                    .overlay(alignment: .top) {
                                        MoodFaceShape(value: Double(mood), drawsOutline: false)
                                            .stroke(DS.Colour.ink.opacity(0.7),
                                                    style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                                            .padding(6)
                                            .frame(width: 28, height: 28)
                                            .background(day.isToday ? BrandColor.accentSoft
                                                        : good ? BrandColor.moodGoodFace : BrandColor.moodQuietFace,
                                                        in: Circle())
                                            .padding(.top, 2)
                                            .opacity(grown ? 1 : 0)
                                    }
                            } else {
                                Capsule().fill(BrandColor.track)
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    .frame(width: 33)
                    Text(day.date.formatted(.dateTime.weekday(.abbreviated)))
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkTertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { if !day.isFuture { onTap(day.date) } }
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(day.isFuture ? [] : .isButton)
                .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue(day.entry.map { MoodWords.mood[$0.mood - 1] } ?? "No check-in")
            }
        }
        .onAppear {
            if reduceMotion { grown = true } else {
                withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: DS.Motion.seconds(0.45))) { grown = true }
            }
        }
    }
}

// From Screens/Mood/EducationViews.swift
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

// From Screens/Mood/SupportScreen.swift
/// The person's own reason, in their words.
struct QuoteCard: View {
    let text: String

    var body: some View {
        HStack(spacing: BrandSpace.small) {
            Rectangle().fill(DS.Colour.ink).frame(width: 3)
            Text(text)
                .achooTypography(BrandType.fieldValue)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(BrandSpace.medium)
        .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Your reason: \(text)")
    }
}
