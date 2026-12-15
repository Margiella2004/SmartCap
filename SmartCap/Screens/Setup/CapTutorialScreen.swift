import AchooDesignSystem
import ContactsUI
import SwiftUI

/// Step 10: four short screens that teach the cap. Opening it here never
/// counts as a dose.
struct CapTutorialScreen: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        let step = model.capSetup.tutorial

        CapFrame(title: "Your cap", isDark: true, onSkip: { model.skipTutorial() }) {
            Group {
                switch step {
                case 0:
                    CapDarkStep(
                        art: ArtName.capOpen, title: "Here's how your cap opens",
                        line: "Push down and turn to open. The light shows when it's ready."
                    ) { EmptyView() } actions: {
                        CapButton("Try it") { model.capSetup.tutorial = 1 }
                    }
                case 1:
                    CapDarkStep(
                        art: ArtName.capOpen, title: "Open your cap once",
                        line: "Push down and turn. This one won't count as a dose."
                    ) {
                        HStack(spacing: BrandSpace.small) {
                            ThinSpinner(size: 22, lineWidth: 2)
                            Text("Waiting for your cap…").achooTypography(BrandType.body)
                        }
                        .accessibilityElement(children: .combine)
                    } actions: {
                        if PrototypeControls.isAvailable {
                            QuietLink(title: "Simulate", onDark: true) { model.fireCapOpened() }
                        }
                    }
                default:
                    CapDarkStep(
                        art: ArtName.capWaiting, title: "Your cap works",
                        line: "Each time you open it and take a pill, we log it for you. You don't have to do anything else."
                    ) { EmptyView() } actions: {
                        CapButton("Go to Home") { model.finishSetup() }
                    }
                }
            }
            .transition(.opacity)
        }
        .animation(DS.Motion.fadeIn, value: step)
        .animation(DS.Motion.fadeIn, value: model.capSetup.tutorialClosed)
    }
}

/// The system contact picker: name and phone only.
struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (TrustedContact) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency CNContactPickerDelegate {
        let onPick: (TrustedContact) -> Void
        init(onPick: @escaping (TrustedContact) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
            onPick(TrustedContact(name: name.isEmpty ? "Your contact" : name, phone: phone))
        }
    }
}
