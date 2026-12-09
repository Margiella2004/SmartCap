import AchooDesignSystem
import SwiftUI

enum Mood: Int, CaseIterable {
    case veryLow = 1, low, okay, good, great

    var title: String {
        switch self {
        case .veryLow: "Very low"
        case .low: "Low"
        case .okay: "Okay"
        case .good: "Good"
        case .great: "Great"
        }
    }
}

private enum Symptom: String, CaseIterable {
    case lowEnergy, lossOfInterest, difficultyConcentrating

    var title: String {
        switch self {
        case .lowEnergy: "Low energy"
        case .lossOfInterest: "Loss of interest"
        case .difficultyConcentrating: "Difficulty concentrating"
        }
    }

    var cardTitle: String {
        switch self {
        case .lowEnergy: "Low\nenergy"
        case .lossOfInterest: "Loss of\ninterest"
        case .difficultyConcentrating: "Difficulty\nconcentrating"
        }
    }
}

private enum Severity: String, CaseIterable {
    case none = "None"
    case mild = "Mild"
    case strong = "Strong"
}

struct CheckInScreen: View {
    var source = "debug"

    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mood: Mood?
    @State private var symptoms: [Symptom: Severity] = [:]
    @State private var needsMood = false
    @State private var shakeCount = 0
    @State private var date = Date()

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                moodBand
                symptomSection
            }
            .frame(maxWidth: .infinity)
        }
        .background { AchooBackdrop(.brand) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Save check-in", action: save)
                    .accessibilityIdentifier("checkin.save")
            }
            .background(BrandColor.paper)
        }
        .foregroundStyle(BrandColor.ink)
        .preferredColorScheme(.dark)
        .environment(\.colorScheme, .light)
        .onAppear {
            model.log.record("checkin_opened", ["source": source])
        }
    }

    private var moodBand: some View {
        VStack(spacing: 0) {
            Text(date, format: Date.VerbatimFormatStyle(format: "\(weekday: .wide), \(day: .defaultDigits) \(month: .wide)", locale: .current, timeZone: .current, calendar: .current))
                .achooTypography(BrandType.searchLabel)
                .foregroundStyle(BrandColor.onBrand)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 44)
                .overlay(alignment: .leading) {
                    AchooIconButton("Close check-in") { dismiss() }
                    .accessibilityIdentifier("checkin.close")
                }

            AchooText("How are you feeling today?", BrandType.hero, color: BrandColor.onBrand)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 32)

            moodChoices
                .padding(.top, 30)
                .modifier(MoodShake(progress: Double(shakeCount)))

            if needsMood {
                AchooText("Pick how you're feeling first", BrandType.guidance, color: BrandColor.danger)
                    .padding(.horizontal, BrandSpace.medium)
                    .padding(.vertical, BrandSpace.micro)
                    .background(BrandColor.dangerSurface, in: Capsule())
                    .padding(.top, 12)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, BrandSpace.page)
        .padding(.bottom, BrandSpace.section)
        .frame(maxWidth: .infinity)
    }

    private var moodChoices: some View {
        Group {
            if typeSize.isAccessibilitySize {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .top)], spacing: 20) {
                    ForEach(Mood.allCases, id: \.self, content: moodButton)
                }
            } else {
                HStack(alignment: .top, spacing: 4) {
                    ForEach(Mood.allCases, id: \.self, content: moodButton)
                }
            }
        }
    }

    private func moodButton(_ option: Mood) -> some View {
        let selected = mood == option
        return Button {
            mood = option
            needsMood = false
            Haptics.play(.select)
            model.log.record("mood_selected", ["value": String(option.rawValue)])
        } label: {
            VStack(spacing: 10) {
                MoodFace(mood: option)
                    .stroke(BrandColor.ink, style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                    .frame(width: 48, height: 48)
                    .background(selected ? BrandColor.accent : BrandColor.card, in: Circle())
                    .overlay(Circle().strokeBorder(selected ? BrandColor.ink : BrandColor.cardBorder, lineWidth: 1))
                AchooText(option.title, BrandType.metadata, color: selected ? BrandColor.ink : BrandColor.supporting)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, BrandSpace.tight)
                    .padding(.vertical, BrandSpace.micro)
                    .background(BrandColor.card, in: Capsule())
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("checkin.mood.\(option.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var symptomSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            AchooText("What are you noticing?", BrandType.section)
                .accessibilityAddTraits(.isHeader)

            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
            layout {
                ForEach(Symptom.allCases, id: \.self, content: symptomCard)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 30)
    }

    private func symptomCard(_ symptom: Symptom) -> some View {
        VStack(spacing: 8) {
            AchooText(typeSize.isAccessibilitySize ? symptom.title : symptom.cardTitle, BrandType.medium)
                .multilineTextAlignment(.center)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.78)
                .frame(height: typeSize.isAccessibilitySize ? nil : 44)
                .padding(.horizontal, 3)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)

            ForEach(Severity.allCases, id: \.self) { severity in
                let selected = (symptoms[symptom] ?? .none) == severity
                Button {
                    symptoms[symptom] = severity
                    Haptics.play(.select)
                    model.log.record("symptom_changed", ["symptom": symptom.rawValue, "severity": severity.rawValue.lowercased()])
                } label: {
                    AchooText(severity.rawValue, BrandType.metadata)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(selected ? BrandColor.successSurface : BrandColor.card, in: Capsule())
                        .overlay { Capsule().strokeBorder(selected ? BrandColor.controlBorder : BrandColor.cardBorder) }
                        .frame(minHeight: BrandSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(symptom.title), \(severity.rawValue)")
                .accessibilityIdentifier("checkin.\(symptom.rawValue).\(severity.rawValue.lowercased())")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .padding(.horizontal, 12)
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.search))
        .overlay { RoundedRectangle(cornerRadius: BrandRadius.search).strokeBorder(BrandColor.cardBorder).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
    }

    private func save() {
        guard mood != nil else {
            model.log.record("save_without_mood")
            needsMood = true
            if !reduceMotion {
                withAnimation(.linear(duration: 0.28)) { shakeCount += 1 }
            }
            AccessibilityNotification.Announcement("Pick how you're feeling first").post()
            return
        }
        if let mood {
            model.dose.setMood(mood.rawValue)
            model.log.record("checkin_saved", ["mood": String(mood.rawValue)])
        }
        Haptics.play(.success)
        dismiss()
    }
}

struct MoodFace: Shape {
    let mood: Mood

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let eyes = side * 0.145
        let mouthY = center.y + side * 0.10
        let halfMouth = side * 0.16
        let curve = CGFloat(mood.rawValue - Mood.okay.rawValue) * side * 0.073
        var path = Path()
        for x in [center.x - eyes, center.x + eyes] {
            path.addEllipse(in: CGRect(x: x - 0.55, y: center.y - side * 0.12 - 0.55, width: 1.1, height: 1.1))
        }
        path.move(to: CGPoint(x: center.x - halfMouth, y: mouthY))
        path.addQuadCurve(
            to: CGPoint(x: center.x + halfMouth, y: mouthY),
            control: CGPoint(x: center.x, y: mouthY + curve * 2)
        )
        return path
    }
}

private struct MoodShake: GeometryEffect {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 5 * sin(progress * 4 * .pi), y: 0))
    }
}
