import AchooDesignSystem
import SwiftUI
import UIKit

// The words on these screens are about care. All placeholders.
// needs clinician review

/// Something that would call, text or message someone. While test mode is on,
/// none of these leave the app: a sheet says what would have happened.
enum SupportAction: Identifiable, Equatable {
    case call(number: String, name: String)
    case text(number: String, body: String?, name: String)
    case link(String, name: String)

    var id: String { summary }

    /// "call Alex at 555 0100"
    var summary: String {
        switch self {
        case .call(let number, let name): "call \(name == number ? number : "\(name) at \(number)")"
        case .text(let number, let body, let name):
            "text \(name == number ? number : "\(name) at \(number)")" + (body.map { " with \u{201C}\($0)\u{201D}" } ?? "")
        case .link(_, let name): "open \(name)"
        }
    }

    @MainActor var testModeLine: String { TestMode.description(of: summary) }

    var url: URL? {
        switch self {
        case .call(let number, _):
            return URL(string: "tel:\(number.filter { $0.isNumber || $0 == "+" })")
        case .text(let number, let body, _):
            let digits = number.filter { $0.isNumber || $0 == "+" }
            guard let body, let encoded = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
                return URL(string: "sms:\(digits)")
            }
            return URL(string: "sms:\(digits)&body=\(encoded)")
        case .link(let address, _):
            return URL(string: address.lowercased().hasPrefix("http") ? address : "https://\(address)")
        }
    }
}

/// Runs a support action, or shows the test-mode sheet in its place.
private struct SupportActionRunner: ViewModifier {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Binding var action: SupportAction?
    @State private var shown: SupportAction?

    func body(content: Content) -> some View {
        content
            .onChange(of: action) { _, next in
                guard let next else { return }
                action = nil
                model.log.record("support_action", ["action": next.summary, "test_mode": String(TestMode.isOn)])
                if TestMode.isOn {
                    shown = next
                } else if let url = next.url {
                    openURL(url)
                }
            }
            .sheet(item: $shown) { item in
                VStack(alignment: .leading, spacing: BrandSpace.medium) {
                    AchooText(item.testModeLine, BrandType.sheet, color: DS.Colour.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("support.testmode")
                    Text("Nothing was called or sent. Test mode is on in this build.")
                        .secondaryStyle()
                        .fixedSize(horizontal: false, vertical: true)
                    PrimaryButton("OK") { shown = nil }
                }
                .padding(Metrics.margin)
                .presentationDetents([.height(260)])
                .presentationCornerRadius(0)
                .preferredColorScheme(.light)
            }
    }
}

extension View {
    func runsSupportActions(_ action: Binding<SupportAction?>) -> some View {
        modifier(SupportActionRunner(action: action))
    }
}

/// The screen a check-in ends on: the mood's own square made big, "Feeling
/// good", then only what was picked, laid out as in the check-in. It stays
/// until the ✕. The low-mood endings (contact a prescriber, message a trusted
/// contact) were removed on Dec 14, 2026; see REMOVED_FEATURES.md.
struct SupportScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The entry that was just saved.
    let entry: MoodEntry?
    var checkedInFrom = "home"
    /// Symptoms just marked gone in "Still noticing these?": offered an Undo.
    var closedSymptoms: [String] = []
    var onUndo: () -> Void = {}
    let onDone: () -> Void

    @State private var undone = false
    @State private var landed = false

    private var doseTaken: Bool { model.dose.state.phase == .taken }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 0) {
                    if let entry {
                        square(entry)
                            .padding(.top, BrandSpace.page)
                        feeling(entry)
                            .padding(.top, BrandSpace.section)
                        VStack(alignment: .leading, spacing: BrandSpace.page) {
                            symptoms(entry)
                            if let note = entry.note, !note.isEmpty {
                                section("Notes") {
                                    Text(note)
                                        .achooTypography(BrandType.body)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(BrandSpace.medium)
                                }
                            }
                        }
                        .padding(.top, BrandSpace.page)
                        doseLine
                            .padding(.top, BrandSpace.medium)
                    }
                }
                .padding(.horizontal, BrandSpace.page)
                .padding(.bottom, BrandSpace.page)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !closedSymptoms.isEmpty && !undone { undoBar }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper.ignoresSafeArea())
        .onAppear {
            model.log.record("support_screen", ["from": checkedInFrom])
            withAnimation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.68).delay(0.1)) { landed = true }
        }
    }

    private var header: some View {
        SheetCloseRow(identifier: "support.close", action: onDone)
            .padding(.trailing, -BrandSpace.micro)
            .overlay {
                Text("Mood logged")
                    .achooTypography(BrandType.section)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.small)
    }

    /// The check-in's mood square, 3.6 times the size, on the same kind of deep
    /// edge as the main button. Solid with the dose, faded without.
    private func square(_ entry: MoodEntry) -> some View {
        let face = MoodFaceShape(value: Double(entry.mood), drawsOutline: false)
        let colour = MoodPalette.color(entry.mood)
        let fill = doseTaken ? colour : MoodPalette.faded(entry.mood)
        let ink = doseTaken ? BrandColor.onBrand : colour
        let shape = RoundedRectangle(cornerRadius: 58, style: .continuous)
        return face
            .stroke(ink, style: StrokeStyle(lineWidth: 8.6, lineCap: .round, lineJoin: .round))
            // The eyes, filled in: at this size their outline leaves a hole.
            .overlay { face.fill(ink).mask(alignment: .top) { Rectangle().frame(height: 54) } }
            .frame(width: 108, height: 108)
            .frame(width: 194, height: 194)
            .background(fill, in: shape)
            .background { shape.fill(fill.mix(with: .black, by: 0.28)).offset(y: 10) }
            .padding(.bottom, 10)
            .scaleEffect(landed ? 1 : 0.8)
            .accessibilityHidden(true)
    }

    private func feeling(_ entry: MoodEntry) -> some View {
        let word = MoodWords.word(MoodWords.mood, entry.mood)?.lowercased() ?? ""
        return (Text("Feeling ") + Text(word).foregroundStyle(BrandColor.accent))
            .achooTypography(BrandType.hero)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("support.feeling")
    }

    /// The check-in's own rows for the symptoms noticed, followed ones first.
    @ViewBuilder
    private func symptoms(_ entry: MoodEntry) -> some View {
        let tracked = model.trackedSymptoms(before: entry.date)
        let followed = tracked.map(\.name).filter { entry.sideEffects[$0] != nil }
        let new = entry.sideEffects.keys.filter { !followed.contains($0) }.sorted {
            (MoodWords.sideEffects.firstIndex(of: $0) ?? .max, $0) < (MoodWords.sideEffects.firstIndex(of: $1) ?? .max, $1)
        }
        let names = followed + new
        if !names.isEmpty {
            section("Symptoms") {
                VStack(spacing: 0) {
                    ForEach(names, id: \.self) { name in
                        if name != names.first {
                            Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                        }
                        let day = tracked.first { $0.name == name }?.day(on: entry.date)
                        SymptomLevelRow(
                            name: name, detail: day.map { "Day \($0)" }, includesNone: day != nil,
                            severity: .constant(entry.sideEffects[name])
                        )
                    }
                }
                .padding(.horizontal, BrandSpace.medium)
                // To read, not to change.
                .allowsHitTesting(false)
            }
        }
    }

    /// The other half of the day: only when the dose isn't logged yet.
    @ViewBuilder
    private var doseLine: some View {
        let phase = model.dose.state.phase
        if phase != .taken, phase != .missed {
            let label = (model.setup.timeOfDay ?? .morning).noun
            HStack(spacing: 4) {
                Text("Your \(label) dose isn't logged yet").achooTypography(BrandType.lead)
                Button {
                    onDone()
                    model.isDoseFocusRequested = true
                } label: {
                    Text("Go to dose").achooTypography(BrandType.lead).underline()
                        .frame(minHeight: BrandSize.touch)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            Text(title)
                .achooTypography(BrandType.section)
                .accessibilityAddTraits(.isHeader)
            content().sectionCard()
        }
    }

    /// "Stopped tracking nausea  Undo", in the toast's dark style.
    private var undoBar: some View {
        let names = closedSymptoms.map(StillNoticingSheet.lower)
        let list = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names.last!
        return HStack(spacing: BrandSpace.small) {
            Text("Stopped tracking \(list)")
                .achooTypography(BrandType.medium)
                .foregroundStyle(DS.Colour.inverse)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                undone = true
                onUndo()
                Haptics.play(.select)
            } label: {
                Text("Undo")
                    .achooTypography(BrandType.strong)
                    .foregroundStyle(BrandColor.accentSoft)
                    .frame(minHeight: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("support.undo")
        }
        .padding(.horizontal, BrandSpace.medium)
        .background(DS.Colour.ink, in: RoundedRectangle(cornerRadius: BrandRadius.option, style: .continuous))
        .padding(.horizontal, Metrics.margin)
        .padding(.bottom, BrandSpace.small)
        .transition(.opacity)
    }
}

/// The prescriber's name, and a phone number or a link.
struct PrescriberForm: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var contact = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, e.g. Dr. Lee", text: $name).textContentType(.name)
                    TextField("Phone number or link", text: $contact)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Kept on this phone only. We'll offer it if you've had a hard few days.")
                }
                if model.setup.prescriber != nil {
                    Button("Remove", role: .destructive) {
                        model.setPrescriber(name: "", contact: "")
                        dismiss()
                    }
                }
            }
            .navigationTitle("Prescriber")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCloseToolbar { dismiss() }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PrimaryButton("Save") {
                    model.setPrescriber(name: name, contact: contact)
                    dismiss()
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.small)
            }
        }
        .presentationDetents([.medium])
        .presentationCornerRadius(0)
        .preferredColorScheme(.light)
        .onAppear {
            name = model.setup.prescriber?.name ?? ""
            contact = model.setup.prescriber?.contact ?? ""
        }
    }
}
