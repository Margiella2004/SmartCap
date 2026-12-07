import SwiftUI

private enum Mood: Int, CaseIterable {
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
    @ScaledMetric(relativeTo: .title2) private var titleSize = 24.0
    @State private var mood: Mood?
    @State private var symptoms: [Symptom: Severity] = [:]
    @State private var needsMood = false
    @State private var shakeCount = 0
    @State private var showsSavePreview = false
    @State private var date = Date()

    private let softGray = Color(white: 244.0 / 255)
    private let selectedGray = Color(white: 227.0 / 255)
    private let dark = Color(white: 61.0 / 255)
    private let ink = Color(white: 26.0 / 255)
    private let secondary = Color(white: 107.0 / 255)

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                moodBand
                symptomSection
            }
            .frame(maxWidth: .infinity)
        }
        .background {
            GeometryReader { geometry in
                Color.white.ignoresSafeArea()
                // Draw outside the scroll view's clip so the status bar joins
                // the gray question band rather than leaving a white strip.
                softGray
                    .frame(height: geometry.safeAreaInsets.top)
                    .offset(y: -geometry.safeAreaInsets.top)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: save) {
                Text("Save check-in")
                    .font(.body)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(.white)
                    .background(dark, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("checkin.save")
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .background(.white)
        }
        .foregroundStyle(ink)
        .preferredColorScheme(.light)
        .alert("Check-in preview", isPresented: $showsSavePreview) {
            Button("Okay", role: .cancel) {}
        } message: {
            Text("Saving will be available in the next milestone.")
        }
        .onAppear {
            model.log.record("checkin_opened", ["source": source])
        }
    }

    private var moodBand: some View {
        VStack(spacing: 0) {
            Text(date, format: Date.VerbatimFormatStyle(format: "\(weekday: .wide), \(day: .defaultDigits) \(month: .wide)", locale: .current, timeZone: .current, calendar: .current))
                .font(.body)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 44)
                .overlay(alignment: .leading) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 17))
                            .foregroundStyle(secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close check-in")
                    .accessibilityIdentifier("checkin.close")
                }

            Text("How are you feeling today?")
                .font(.system(size: titleSize, weight: .semibold))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 32)

            moodChoices
                .padding(.top, 30)
                .modifier(MoodShake(progress: Double(shakeCount)))

            if needsMood {
                Text("Pick how you're feeling first")
                    .font(.system(size: 13))
                    .foregroundStyle(ink)
                    .padding(.top, 12)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 16)
        .padding(.bottom, 48)
        .frame(maxWidth: .infinity)
        .background(softGray.ignoresSafeArea(edges: .top))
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
                    .stroke(ink, style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
                    .frame(width: 52, height: 52)
                    .background(selected ? selectedGray : .white, in: Circle())
                    .overlay(Circle().strokeBorder(selected ? dark : .clear, lineWidth: 1.5))
                Text(option.title)
                    .font(typeSize.isAccessibilitySize ? .subheadline : .system(size: 13))
                    .foregroundStyle(selected ? ink : secondary)
                    .multilineTextAlignment(.center)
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
            Text("What are you noticing?")
                .font(.title3.weight(.semibold))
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
            Text(typeSize.isAccessibilitySize ? symptom.title : symptom.cardTitle)
                .font(typeSize.isAccessibilitySize ? .body : .system(size: 15))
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
                    Text(severity.rawValue)
                        .font(typeSize.isAccessibilitySize ? .subheadline : .system(size: 13))
                        .foregroundStyle(selected ? .white : ink)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(selected ? dark : .white, in: Capsule())
                        .contentShape(Capsule())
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
        .background(softGray, in: RoundedRectangle(cornerRadius: 14))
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
        showsSavePreview = true
    }
}

private struct MoodFace: Shape {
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
