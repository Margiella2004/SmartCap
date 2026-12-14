import AchooDesignSystem
import SwiftUI
import UIKit

// The words on these screens are about crisis and care. All placeholders.
// needs clinician review

/// Something that would call, text or message someone. While test mode is on,
/// none of these leave the app: a sheet says what would have happened.
enum SupportAction: Identifiable, Equatable {
    case call(number: String, name: String)
    case text(number: String, body: String?, name: String)
    case link(String, name: String)

    var id: String { summary }

    /// "call 988"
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

/// The screen a check-in ends on (Part 10, section 6): one of four, by tier.
struct SupportScreen: View {
    @Environment(OnboardingModel.self) private var model

    let tier: SupportTier
    /// The entry that was just saved, or `nil` when opened from "Need help now?".
    let entry: MoodEntry?
    var checkedInFrom = "home"
    let onDone: () -> Void
    let onHelp: () -> Void
    /// The Help tab has nothing to close, so it hides "Done".
    var showsDone = true

    @State private var action: SupportAction?
    @State private var isPickingContact = false
    @State private var isAddingPrescriber = false
    @State private var showsFeelingNothing = false
    @State private var touched = false

    var body: some View {
        let contact = model.setup.trustedContact

        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                AchooText(heading, BrandType.hero, color: DS.Colour.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 56)
                Text(bodyText)
                    .achooTypography(BrandType.body)
                    .fixedSize(horizontal: false, vertical: true)

                doseLine

                switch tier {
                case .okay:
                    if let entry {
                        HStack(spacing: BrandSpace.small) {
                            MoodFaceView(value: Double(entry.mood), size: 32)
                            Text(MoodWords.summary(entry)).achooTypography(BrandType.body)
                        }
                        .accessibilityElement(children: .combine)
                    }
                case .lowDay:
                    if let reason = model.setup.reason { QuoteCard(text: reason) }
                    if let contact {
                        Button("Message \(contact.name)") { message(contact) }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                    } else {
                        Button("Add someone you trust") { isPickingContact = true }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                    }
                    divider("Not now?")
                    Button("Done for today", action: onDone).buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    if model.offersFeelingNothing() {
                        QuietLink(title: "Feeling nothing yet?") { showsFeelingNothing = true }
                    }
                case .lowForAWhile:
                    if let prescriber = model.setup.prescriber, !prescriber.contact.isEmpty {
                        Button("Contact my prescriber") {
                            action = prescriber.isLink
                                ? .link(prescriber.contact, name: "\(prescriber.name)'s page")
                                : .call(number: prescriber.contact, name: prescriber.name)
                        }
                        .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                    } else {
                        Button("Add my prescriber's contact") { isAddingPrescriber = true }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: true))
                    }
                    divider("Want support sooner?")
                    if let contact {
                        Button("Message \(contact.name)") { message(contact) }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    } else {
                        Button("Add someone you trust") { isPickingContact = true }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                    }
                    QuietLink(title: "Need help now?", action: onHelp)
                case .needsHelpNow:
                    helpList(contact)
                    Text("SmartCap doesn't monitor your answers in real time and can't respond in an emergency.")
                        .secondaryStyle()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsDone {
                FooterBar {
                    Button("Done", action: onDone)
                        .buttonStyle(LinkButtonStyle())
                        .opacity(tier == .needsHelpNow ? 0.7 : 1)
                        .accessibilityIdentifier("support.done")
                }
            }
        }
        .simultaneousGesture(TapGesture().onEnded { touched = true })
        .runsSupportActions($action)
        .sheet(isPresented: $isPickingContact) {
            ContactPicker { model.setTrustedContact($0) }.ignoresSafeArea()
        }
        .sheet(isPresented: $isAddingPrescriber) {
            PrescriberForm().environment(model)
        }
        .sheet(isPresented: $showsFeelingNothing) {
            FeelingNothingSheet().environment(model)
        }
        .task {
            model.log.record("support_screen", ["tier": String(tier.rawValue)])
            // An okay day closes by itself, unless it is touched.
            guard tier == .okay else { return }
            do { try await Task.sleep(for: .seconds(2.5)) } catch { return }
            if !touched { onDone() }
        }
    }

    // needs clinician review
    private var heading: String {
        switch tier {
        case .okay: "Saved."
        case .lowDay: "Rough day."
        case .lowForAWhile: "It's been a hard few days."
        case .needsHelpNow: "You don't have to handle this alone."
        }
    }

    // needs clinician review
    private var bodyText: String {
        switch tier {
        case .okay: "Thanks for checking in."
        case .lowDay: "That happens. Talking to someone you trust can help."
        case .lowForAWhile:
            "This is worth mentioning to your prescriber or therapist. They can help, and it may be something about your medication they can adjust."
        case .needsHelpNow:
            "If you're thinking about harming yourself or feel unsafe, reach out now. It's free and confidential, 24/7."
        }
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

    private func divider(_ prompt: String) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.small) {
            Line()
                .stroke(DS.Colour.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .frame(height: 1)
            Text(prompt).secondaryStyle()
        }
        .padding(.top, BrandSpace.small)
    }

    private func message(_ contact: TrustedContact) {
        action = .text(number: contact.phone, body: "Hey, having a rough day. Free to talk?", name: contact.name)
    }

    // needs clinician review
    private func helpList(_ contact: TrustedContact?) -> some View {
        GroupedCard {
            helpRow("phone", "988 Suicide & Crisis Lifeline", "Call or text 988", buttons: [
                ("Call", .call(number: "988", name: "988")),
                ("Text", .text(number: "988", body: nil, name: "988")),
            ])
            helpRow("message", "Crisis Text Line", "Text HOME to 741741", buttons: [
                ("Text", .text(number: "741741", body: "HOME", name: "741741")),
            ])
            helpRow("cross.case", "Emergency", "Call 911 if you're in danger", buttons: [
                ("Call", .call(number: "911", name: "911")),
            ], showsDivider: contact != nil)
            if let contact {
                helpRow("person", contact.name, "Reach out to someone you know", buttons: [
                    ("Message", .text(number: contact.phone, body: nil, name: contact.name)),
                ], showsDivider: false)
            }
        }
    }

    private func helpRow(
        _ symbol: String, _ title: String, _ subtitle: String,
        buttons: [(String, SupportAction)], showsDivider: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.tight) {
            HStack(spacing: BrandSpace.small) {
                Image(systemName: symbol).frame(width: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).achooTypography(BrandType.fieldValue)
                    Text(subtitle).secondaryStyle()
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if buttons.count == 1, let item = buttons.first {
                    Button(item.0) { action = item.1 }
                        .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                        .accessibilityLabel("\(item.0) \(title)")
                }
            }
            // Two buttons sit under the name, so it never wraps into a column.
            if buttons.count > 1 {
                HStack(spacing: BrandSpace.tight) {
                    ForEach(buttons, id: \.0) { item in
                        Button(item.0) { action = item.1 }
                            .buttonStyle(CapsuleChoiceStyle(isFilled: false))
                            .accessibilityLabel("\(item.0) \(title)")
                    }
                }
                .padding(.leading, 24 + BrandSpace.small)
            }
        }
        .padding(.horizontal, BrandSpace.medium)
        .padding(.vertical, BrandSpace.small)
        .frame(minHeight: 72)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, BrandSpace.medium) }
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.setPrescriber(name: name, contact: contact)
                        dismiss()
                    }
                }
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
