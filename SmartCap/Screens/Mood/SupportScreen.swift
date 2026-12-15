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

/// The screen a check-in ends on: "Saved." for every check-in, closing by
/// itself unless touched. The low-mood endings (contact a prescriber, message
/// a trusted contact) were removed on Dec 14, 2026; the trusted contact is
/// only for missed doses now. See REMOVED_FEATURES.md.
struct SupportScreen: View {
    @Environment(OnboardingModel.self) private var model

    /// The entry that was just saved.
    let entry: MoodEntry?
    var checkedInFrom = "home"
    /// Symptoms just marked gone in "Still noticing these?": offered an Undo.
    var closedSymptoms: [String] = []
    var onUndo: () -> Void = {}
    let onDone: () -> Void

    @State private var touched = false
    @State private var undone = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                AchooText("Saved.", BrandType.hero, color: DS.Colour.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 56)
                Text("Thanks for checking in.")
                    .achooTypography(BrandType.body)

                doseLine

                if let entry {
                    HStack(spacing: BrandSpace.small) {
                        MoodFaceView(value: Double(entry.mood), size: 32)
                        Text(MoodWords.summary(entry)).achooTypography(BrandType.body)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if !closedSymptoms.isEmpty && !undone { undoBar }
                FooterBar {
                    Button("Done", action: onDone)
                        .buttonStyle(LinkButtonStyle())
                        .accessibilityIdentifier("support.done")
                }
            }
        }
        .simultaneousGesture(TapGesture().onEnded { touched = true })
        .task {
            model.log.record("support_screen", ["from": checkedInFrom])
            // Longer when there's an Undo to reach.
            do { try await Task.sleep(for: .seconds(closedSymptoms.isEmpty ? 2.5 : 6)) } catch { return }
            if !touched { onDone() }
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
                touched = true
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

    /// The other half of the day: only when the dose isn't logged yet.
    @ViewBuilder
    private var doseLine: some View {
        let phase = model.dose.state.phase
        if entry != nil, phase != .taken, phase != .missed {
            let label = (model.setup.timeOfDay ?? .morning).noun
            HStack(spacing: 4) {
                Text("Your \(label) dose isn't logged yet").secondaryStyle()
                Button {
                    onDone()
                    model.isDoseFocusRequested = true
                } label: {
                    Text("Go to dose").achooTypography(BrandType.lead).underline().foregroundStyle(DS.Colour.ink)
                        .frame(minHeight: BrandSize.touch)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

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
