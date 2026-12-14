import AchooDesignSystem
import SwiftUI

/// The daily check-in, on one screen: a mood slider (the only required
/// answer), optional symptom chips that tap through mild, strong and off, and
/// a note that stays folded away until asked for. Saving ends on the screen
/// that fits how the answers add up. Never needs or changes the dose.
struct CheckInScreen: View {
    var source = "debug"
    var date = Date()
    var startsAtHelp = false

    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: Equatable {
        case form
        case confirm(MoodEntry)
        case help
    }

    @State private var step: Step = .form
    @State private var draft = MoodDraft()
    /// The face's value while the mood knob is dragged.
    @State private var faceValue: Double = 3
    @State private var needsMood = false
    @State private var shake = 0
    @State private var didSave = false
    @State private var showsNote = false
    /// The person's own word when they pick "Other".
    @State private var otherWord = ""
    /// Low-energy mode starts with only the mood slider; this shows the rest.
    @State private var showsMore = false
    @FocusState private var otherFocused: Bool
    @FocusState private var noteFocused: Bool

    private var isToday: Bool { Calendar.current.isDate(date, inSameDayAs: model.ladderNow()) }

    var body: some View {
        Group {
            switch step {
            case .form: form.transition(.opacity)
            case .confirm(let entry):
                SupportScreen(tier: entry.tier, entry: entry, checkedInFrom: source, onDone: close) {
                    step = .help
                }
                .overlay(alignment: .topTrailing) { closeButton.padding(.trailing, BrandSpace.tight) }
                .transition(.opacity)
            case .help:
                SupportScreen(tier: .needsHelpNow, entry: nil, checkedInFrom: source, onDone: close) {}
                    .overlay(alignment: .topTrailing) { closeButton.padding(.trailing, BrandSpace.tight) }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandColor.paper.ignoresSafeArea())
        .foregroundStyle(DS.Colour.ink)
        .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: step)
        .preferredColorScheme(.light)
        .onAppear {
            draft = model.moodDraft(for: date)
            faceValue = Double(draft.mood ?? 3)
            showsNote = !draft.note.isEmpty
            if startsAtHelp { step = .help }
        }
    }

    private var closeButton: some View {
        Button(action: close) {
            HL.close.view(size: 20)
                .foregroundStyle(DS.Colour.ink)
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .accessibilityIdentifier("checkin.close")
    }

    private func close() {
        if !didSave, step == .form {
            model.checkInSkipped = true
            model.log.record("checkin_skipped", ["source": source])
        }
        dismiss()
    }

    // MARK: The form

    private var form: some View {
        let lowEnergy = model.setup.lowEnergyCheckIn == true && !showsMore
        let showsEffects = model.showsSideEffects(on: date) && !lowEnergy
        let dayText = isToday ? "today?" : "on"
        let dateText = DoseFormat.shortDay(date)

        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    BackCircle(label: "Close", action: close)
                        .accessibilityIdentifier("checkin.close")
                    Spacer()
                }
                .padding(.leading, -BrandSpace.micro)

                (Text("How are you feeling \(dayText) ") + Text(dateText).foregroundStyle(BrandColor.accent))
                    .achooTypography(BrandType.hero)
                    .foregroundStyle(DS.Colour.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.medium)

                sectionTitle("Mood")
                    .padding(.top, BrandSpace.page)
                HStack(spacing: 0) {
                    ForEach(1...5, id: \.self) { value in
                        MoodTile(value: value, isSelected: draft.mood == value) {
                            Haptics.play(.select)
                            draft.mood = value
                            faceValue = Double(value)
                            needsMood = false
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, BrandSpace.medium)
                .padding(.horizontal, BrandSpace.tight)
                .sectionCard()
                .modifier(ShakeEffect(travel: 8, shakes: CGFloat(shake)))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("checkin.mood")

                if showsEffects {
                    sectionTitle("Symptoms")
                        .padding(.top, BrandSpace.page)
                    Text("Optional. Tap any you noticed, then set how strong.")
                        .captionStyle()
                        .padding(.bottom, BrandSpace.tight)

                    VStack(alignment: .leading, spacing: BrandSpace.small) {
                        FlowLayout(spacing: 6) {
                            ForEach(MoodWords.sideEffects, id: \.self) { name in
                                SymptomChip(name: name, severity: draft.sideEffects[name]) { cycle(name) }
                            }
                        }
                        if draft.sideEffects["Other"] != nil {
                            TextField("What else have you noticed?", text: $otherWord)
                                .achooTypography(BrandType.body)
                                .focused($otherFocused)
                                .submitLabel(.done)
                                .padding(.horizontal, BrandSpace.medium)
                                .frame(minHeight: 48)
                                .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: BrandRadius.chip, style: .continuous)
                                        .strokeBorder(otherFocused ? BrandColor.accent : Color.clear, lineWidth: 2)
                                }
                                .transition(.opacity)
                                .accessibilityIdentifier("checkin.other")
                        }
                    }
                    .padding(BrandSpace.small)
                    .sectionCard()

                    // One slider per symptom picked, to set how strong it was.
                    let picked = MoodWords.sideEffects.filter { draft.sideEffects[$0] != nil }
                    if !picked.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(picked.enumerated()), id: \.element) { index, name in
                                if index > 0 {
                                    Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                                }
                                SymptomLevelRow(
                                    name: name == "Other" && !otherWord.isEmpty ? otherWord : name,
                                    severity: Binding(
                                        get: { draft.sideEffects[name] ?? .mild },
                                        set: { draft.sideEffects[name] = $0 }
                                    )
                                )
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .padding(.horizontal, BrandSpace.medium)
                        .sectionCard()
                        .padding(.top, BrandSpace.small)
                        .transition(.opacity)
                    }
                }

                if lowEnergy {
                    LinkButton("Add symptoms or a note") {
                        withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard) { showsMore = true }
                    }
                    .padding(.top, BrandSpace.medium)
                    .accessibilityIdentifier("checkin.more")
                } else {
                    sectionTitle("Notes")
                        .padding(.top, BrandSpace.page)
                    Group {
                        if showsNote {
                            TextField("Anything else? (optional)", text: $draft.note, axis: .vertical)
                                .achooTypography(BrandType.body)
                                .lineLimit(3...6)
                                .focused($noteFocused)
                                .frame(minHeight: 84, alignment: .topLeading)
                                .accessibilityIdentifier("checkin.note")
                        } else {
                            Button {
                                showsNote = true
                                noteFocused = true
                            } label: {
                                HStack(spacing: BrandSpace.tight) {
                                    HL.plus.view(size: 16).foregroundStyle(BrandColor.accent)
                                    Text("Add a note").achooTypography(BrandType.body)
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(DS.Colour.ink)
                                .frame(minHeight: BrandSize.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("checkin.addNote")
                        }
                    }
                    .padding(BrandSpace.medium)
                    .sectionCard()
                }
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.small)
            .padding(.bottom, BrandSpace.page)
            .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: showsNote)
            .animation(DS.Motion.fadeQuick, value: draft.sideEffects["Other"] != nil)
            .animation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springStandard, value: Set(draft.sideEffects.keys))
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(BrandColor.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Save") { save() }
                    .accessibilityIdentifier("checkin.save")
            }
        }
    }

    private func sectionTitle(_ title: String, isAlert: Bool = false) -> some View {
        Text(title)
            .achooTypography(BrandType.section)
            .foregroundStyle(isAlert ? BrandColor.accentDeep : DS.Colour.ink)
            .contentTransition(.opacity)
            .padding(.bottom, BrandSpace.tight)
            .accessibilityAddTraits(.isHeader)
    }

    /// Off, then mild, then strong, then off again.
    private func cycle(_ name: String) {
        Haptics.play(.buttonPress)
        switch draft.sideEffects[name] {
        case nil: draft.sideEffects[name] = .mild
        default: draft.sideEffects[name] = nil
        }
        draft.noneToday = false
    }

    private func save() {
        guard draft.mood != nil else {
            needsMood = true
            Haptics.play(.nudge)
            withAnimation(reduceMotion ? nil : .linear(duration: 0.35)) { shake += 1 }
            return
        }
        noteFocused = false
        otherFocused = false
        // "Other" is saved under the person's own word when they gave one.
        var draft = draft
        let word = otherWord.trimmingCharacters(in: .whitespacesAndNewlines)
        if let severity = draft.sideEffects["Other"], !word.isEmpty {
            draft.sideEffects["Other"] = nil
            draft.sideEffects[String(word.prefix(40))] = severity
        }
        guard let entry = model.saveMood(draft, for: date) else { return }
        didSave = true
        Haptics.play(.success)
        if isToday {
            step = .confirm(entry)
        } else {
            // Past entries don't show the support screen; the day's page links to it.
            dismiss()
        }
    }
}

/// A symptom that taps through mild (outlined) and strong (filled). The word
/// is always written out, so the state never rests on colour alone.
/// A symptom chip: tap to pick it, tap again to take it off. How strong it
/// was is set on the slider that appears under the chips.
private struct SymptomChip: View {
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

/// A picked symptom with a three-stop slider: Mild, Moderate, Strong.
private struct SymptomLevelRow: View {
    let name: String
    @Binding var severity: MoodEntry.Severity

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragFraction: Double?

    private static let levels: [MoodEntry.Severity] = [.mild, .moderate, .strong]
    private let knob: CGFloat = 28

    static func word(_ severity: MoodEntry.Severity) -> String {
        switch severity {
        case .mild: "Mild"
        case .moderate: "Moderate"
        case .strong: "Strong"
        }
    }

    private var index: Int { Self.levels.firstIndex(of: severity) ?? 0 }
    private var fraction: Double { dragFraction ?? Double(index) / 2 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                Spacer(minLength: BrandSpace.tight)
                Text(Self.word(severity))
                    .achooTypography(BrandType.medium)
                    .foregroundStyle(BrandColor.accentDeep)
                    .contentTransition(.opacity)
            }

            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                ZStack(alignment: .leading) {
                    Capsule().fill(BrandColor.track).frame(height: 8)
                    Capsule().fill(BrandColor.accent)
                        .frame(width: knob / 2 + travel * fraction + 4, height: 8)
                    // Three stop dots on the track.
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { stop in
                            Circle()
                                .fill(Double(stop) / 2 <= fraction ? BrandColor.onBrand.opacity(0.8) : BrandColor.controlBorder)
                                .frame(width: 4, height: 4)
                                .frame(maxWidth: .infinity, alignment: stop == 0 ? .leading : stop == 2 ? .trailing : .center)
                        }
                    }
                    .padding(.horizontal, knob / 2 - 2)
                    Circle()
                        .fill(BrandColor.card)
                        .overlay { Circle().strokeBorder(BrandColor.accent, lineWidth: 3) }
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
                            let before = Int((fraction * 2).rounded())
                            dragFraction = next
                            if Int((next * 2).rounded()) != before { Haptics.play(.sliderStop) }
                        }
                        .onEnded { _ in
                            let stop = Int(((dragFraction ?? fraction) * 2).rounded())
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springSnappy) {
                                dragFraction = nil
                                severity = Self.levels[stop]
                            }
                        }
                )
            }
            .frame(height: knob)

            HStack {
                Text("Mild")
                Spacer()
                Text("Moderate")
                Spacer()
                Text("Strong")
            }
            .achooTypography(BrandType.footnote)
            .foregroundStyle(DS.Colour.inkSecondary)
        }
        .padding(.vertical, BrandSpace.medium)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), how strong")
        .accessibilityValue(Self.word(severity))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: severity = Self.levels[min(index + 1, 2)]
            case .decrement: severity = Self.levels[max(index - 1, 0)]
            @unknown default: break
            }
        }
    }
}

private struct MoodTile: View {
    let value: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                MoodFaceShape(value: Double(value), drawsOutline: false)
                    .stroke(isSelected ? BrandColor.onBrand : BrandColor.accentDeep,
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .padding(12)
                    .frame(width: 54, height: 54)
                    .background(isSelected ? BrandColor.accent : BrandColor.accentWash,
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

private extension View {
    /// A white card with the section radius and a hairline.
    func sectionCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous).strokeBorder(BrandColor.cardBorder)
            }
    }
}

private struct ShakeEffect: GeometryEffect {
    var travel: CGFloat
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: travel * sin(shakes * .pi * 6), y: 0))
    }
}

extension View {
    /// A white card with the standard radius, border and padding.
    func cardSurface(padding: CGFloat = 20) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(DS.Colour.card, in: RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.Space.cardRadius, style: .continuous).strokeBorder(BrandColor.cardBorder)
            }
    }
}
