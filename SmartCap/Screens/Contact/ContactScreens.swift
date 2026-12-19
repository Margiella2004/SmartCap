import AchooDesignSystem
import ContactsUI
import MessageUI
import SwiftUI

// Phase 5: missed doses and the trusted contact. Every Level 1–3 sheet
// slides up over a dimmed Home. The copy is in ContactCopy (needs clinician
// review). Test mode never sends a text.

// MARK: #19, #20, #24, #25, #26 Sheets

struct ContactSheetView: View {
    @Environment(OnboardingModel.self) private var model
    let sheet: ContactSheet
    @State private var toast: String?

    private var contact: TrustedContact? { model.setup.trustedContact }
    private var name: String { contact?.firstName ?? "them" }

    var body: some View {
        content
            .fittedSheet()
            .interactiveDismissDisabled(sheet == .warning)
            .toast($toast, duration: 2)
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        // #19
        case .missedOnce:
            SheetLayout(title: ContactCopy.missedOnceTitle, message: ContactCopy.missedOnceBody, art: "art.missed.once",
                        onClose: { model.acknowledgeMissedDose() }) {
                PrimaryButton(ContactCopy.missedOnceOK) { model.acknowledgeMissedDose() }
                    .accessibilityIdentifier("missed.ok")
                PlainTextButton(ContactCopy.missedOnceTook) { model.missedDoseWasTaken() }
                    .accessibilityIdentifier("missed.took")
            }

        // #20
        case .offer:
            SheetLayout(title: ContactCopy.offerTitle, message: ContactCopy.offerBody, art: "art.contact.offer", onClose: {
                model.declineContactOffer()
            }) {
                Text(ContactCopy.offerEyebrow)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .padding(.top, BrandSpace.tight)
            } buttons: {
                PrimaryButton(ContactCopy.offerChoose) { model.chooseSomeone() }
                    .accessibilityIdentifier("offer.choose")
                PlainTextButton(ContactCopy.offerNotNow) { model.declineContactOffer() }
                if model.offersNeverAskAgain {
                    PlainTextButton(ContactCopy.offerNever, color: DS.Colour.inkSecondary) { model.neverOfferContact() }
                }
            }

        // #24
        case .notAccepted:
            SheetLayout(title: ContactCopy.notAcceptedTitle(name), message: ContactCopy.notAcceptedBody,
                        onClose: { model.contactSheet = nil }) {
                PrimaryButton("Remind \(name)") {
                    if TestMode.isOn { toast = TestMode.description(of: "text \(name)") }
                    model.remindContact()
                }
                PlainTextButton("Choose someone else") { model.chooseSomeoneElse() }
            }

        // #25
        case .warning:
            let time = (model.setup.contactDeadline ?? Date()).formatted(date: .omitted, time: .shortened)
            SheetLayout(title: ContactCopy.warningTitle(name, at: time), message: ContactCopy.warningBody) {
                HStack(spacing: BrandSpace.small) {
                    Text(contact?.initials ?? "?")
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                        .frame(width: 40, height: 40)
                        .background(BrandColor.accentWash, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact?.name ?? "").achooTypography(BrandType.fieldValue)
                        Text("Your bottle is ringing").achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(BrandSpace.medium)
                .settingsCard()
                .padding(.top, BrandSpace.medium)
            } buttons: {
                PrimaryButton(ContactCopy.warningTook) { model.warningTookIt() }
                    .accessibilityIdentifier("warning.took")
                PlainTextButton(ContactCopy.warningOK(name)) { model.warningImOK() }
                    .accessibilityIdentifier("warning.ok")
            }

        // #26
        case .sent:
            SheetLayout(title: ContactCopy.sentTitle(name), message: ContactCopy.sentBody(name), art: "art.contact.sent",
                        onClose: { model.contactSheet = nil }) {
                PrimaryButton(ContactCopy.sentMessage(name)) {
                    if let line = model.messageContact() { toast = line }
                }
                PlainTextButton("Done") { model.contactSheet = nil }
            }
        }
    }
}

// MARK: #21–23 Sign-up

struct ContactSetupFlow: View {
    @Environment(OnboardingModel.self) private var model
    @State private var picked: PickedContact?
    @State private var showsPreview = false
    @State private var showsWaiting = false

    struct PickedContact: Equatable {
        var name: String
        var phone: String
    }

    var body: some View {
        NavigationStack {
            ContactHowItWorksScreen { contact in
                picked = contact
                showsPreview = true
            }
            .navigationDestination(isPresented: $showsPreview) {
                if let picked {
                    ContactPreviewScreen(contact: picked) {
                        model.saveInvitedContact(name: picked.name, phone: picked.phone)
                        showsWaiting = true
                    }
                    .navigationDestination(isPresented: $showsWaiting) {
                        ContactWaitingScreen()
                    }
                }
            }
        }
        .tint(BrandColor.ink)
    }
}

/// #21. Three steps in Cash App's row style, then "Choose someone", which
/// opens the system contact picker. SmartCap only reads the one contact picked.
struct ContactHowItWorksScreen: View {
    @Environment(OnboardingModel.self) private var model
    let onPicked: (ContactSetupFlow.PickedContact) -> Void
    @State private var picker = ContactPickerPresenter()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ArtPanel(name: "art.contact.how")
                    .frame(height: 200)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: BrandSpace.tight) {
                    Text(ContactCopy.howTitle)
                        .achooTypography(BrandType.onboardingTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(ContactCopy.howFooter)
                        .achooTypography(BrandType.body)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                .padding(.top, BrandSpace.page)
                // Cash App's rows: an icon, a bold line and a grey line, no card.
                VStack(alignment: .leading, spacing: BrandSpace.page) {
                    ForEach(Array(ContactCopy.howSteps.enumerated()), id: \.offset) { _, step in
                        HStack(alignment: .top, spacing: BrandSpace.small) {
                            Image(systemName: step.symbol)
                                .font(.system(size: 17))
                                .frame(width: 24)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.title).achooTypography(BrandType.fieldValue)
                                Text(step.detail).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, BrandSpace.page)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton("Choose someone") {
                picker.present { name, phone in
                    onPicked(.init(name: name, phone: phone))
                }
            }
            .accessibilityIdentifier("contact.choose")
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, BrandSpace.tight)
            .background(BrandColor.paper)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SheetCloseButton { model.isContactSetupPresented = false }
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
    }
}

/// #22. What the contact will get: the invite, and the one text that could
/// follow. "Send invite" opens Messages with the invite written; the person
/// taps Send. Test mode only says so.
struct ContactPreviewScreen: View {
    let contact: ContactSetupFlow.PickedContact
    let onSent: () -> Void
    @State private var showsComposer = false
    @State private var toast: String?
    @Environment(\.dismiss) private var dismiss

    private var firstName: String { contact.name.split(separator: " ").first.map(String.init) ?? contact.name }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BrandSpace.medium) {
                Text(ContactCopy.previewTitle)
                    .achooTypography(BrandType.onboardingTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(ContactCopy.previewBody)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                bubble(label: "The invite, from you", text: ContactCopy.inviteText(firstName), fromYou: true)
                bubble(label: "Only if needed, from SmartCap", text: ContactCopy.checkInText(firstName), fromYou: false)

                Label(ContactCopy.previewNever, systemImage: "lock")
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton("Send invite") { send() }
                .accessibilityIdentifier("contact.send")
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.tight)
                .background(BrandColor.paper)
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { BackCircle { dismiss() } }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .toast($toast, duration: 2)
        .sheet(isPresented: $showsComposer) {
            MessageComposer(recipient: contact.phone, body: ContactCopy.inviteText(firstName)) { sent in
                showsComposer = false
                if sent { onSent() }
            }
            .ignoresSafeArea()
        }
    }

    private func send() {
        if GameLink.shared.isOn {
            // On stage nothing is sent either, but it goes without saying.
            onSent()
        } else if TestMode.isOn || !MFMessageComposeViewController.canSendText() {
            toast = TestMode.description(of: "text \(firstName) an invite")
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                onSent()
            }
        } else {
            showsComposer = true
        }
    }

    private func bubble(label: String, text: String, fromYou: Bool) -> some View {
        VStack(alignment: fromYou ? .trailing : .leading, spacing: BrandSpace.micro) {
            Text(label).achooTypography(BrandType.footnote).foregroundStyle(DS.Colour.inkSecondary)
            Text(text)
                .achooTypography(BrandType.body)
                .foregroundStyle(fromYou ? BrandColor.onBrand : DS.Colour.ink)
                .padding(BrandSpace.small)
                .background(fromYou ? BrandColor.accent : BrandColor.quiet, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: fromYou ? .trailing : .leading)
        .padding(fromYou ? .leading : .trailing, BrandSpace.section)
        .accessibilityElement(children: .combine)
    }
}

/// #23. One screen, two states: waiting, then "[Name] said yes".
struct ContactWaitingScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let contact = model.setup.trustedContact
        let name = contact?.firstName ?? "them"
        let accepted = contact?.invite == .accepted

        VStack(spacing: 0) {
            Spacer()
            ZStack {
                Circle().fill(accepted ? BrandColor.accent : BrandColor.accentWash).frame(width: 96, height: 96)
                if accepted {
                    HL.check.view(size: 40).foregroundStyle(BrandColor.onBrand)
                } else {
                    Text(contact?.initials ?? "?")
                        .achooTypography(BrandType.sheet)
                        .foregroundStyle(BrandColor.accentDeep)
                }
            }
            .animation(DS.Motion.springStandard, value: accepted)
            OnboardingTitle(
                title: accepted ? ContactCopy.acceptedTitle(name) : ContactCopy.waitingTitle(name),
                message: accepted ? ContactCopy.acceptedBody(name) : ContactCopy.waitingBody(name)
            )
            .padding(.top, BrandSpace.page)
            .accessibilityIdentifier(accepted ? "contact.accepted" : "contact.waiting")
            if !accepted {
                ProgressView().padding(.top, BrandSpace.page)
            }
            Spacer()
        }
        .padding(.horizontal, Metrics.margin)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton(accepted ? "Done" : "Close") { model.isContactSetupPresented = false }
                .accessibilityIdentifier("contact.done")
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.tight)
        }
        .navigationBarBackButtonHidden(true)
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .task {
            // The fake service: they say yes a few seconds later.
            try? await Task.sleep(for: .seconds(FakeInvites.acceptAfter))
            withAnimation(DS.Motion.springStandard) { model.contactAccepted() }
        }
    }
}

// MARK: System pickers

/// Presents the system contact picker from the top view controller. It runs
/// out of process, so SmartCap sees only the contact that was picked.
@MainActor
@Observable
final class ContactPickerPresenter: NSObject, CNContactPickerDelegate {
    @ObservationIgnored private var onPick: ((String, String) -> Void)?

    func present(onPick: @escaping (String, String) -> Void) {
        self.onPick = onPick
        let picker = CNContactPickerViewController()
        picker.delegate = self
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        Self.topController()?.present(picker, animated: true)
    }

    nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
        let name = CNContactFormatter.string(from: contact, style: .fullName) ?? contact.givenName
        let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
        MainActor.assumeIsolated {
            onPick?(name, phone)
            onPick = nil
        }
    }

    nonisolated func contactPickerDidCancel(_ picker: CNContactPickerViewController) {}

    static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

/// The system Messages composer with the invite written. The person taps Send.
struct MessageComposer: UIViewControllerRepresentable {
    let recipient: String
    let body: String
    let onFinish: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.recipients = [recipient]
        controller.body = body
        controller.messageComposeDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onFinish: (Bool) -> Void
        init(onFinish: @escaping (Bool) -> Void) { self.onFinish = onFinish }

        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            onFinish(result == .sent)
        }
    }
}
