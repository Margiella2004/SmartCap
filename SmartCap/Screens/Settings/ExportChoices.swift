import AchooDesignSystem
import SwiftUI

/// Which check-in details go into the PDF. Doses are always included.
struct ExportDetails: Hashable {
    var mood = true
    var symptoms = true
    var notes = false
}

/// "Choose what to export" (node 198:326): the first export step. Medication
/// history is always in; mood, symptoms and notes are each a tick.
struct ExportChoicesScreen: View {
    /// Closes the export and goes back to Home.
    var onFinish: () -> Void = {}
    @State private var details = ExportDetails()
    @State private var goesOn = false

    var body: some View {
        VStack(spacing: 0) {
            PushedTopBar(title: "Medication history")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // The illustration is a named image slot; the artwork comes from design.
                    ArtSlot(name: "art.export.choose", size: 184)
                        .frame(maxWidth: .infinity)
                        .padding(.top, BrandSpace.small)
                        .accessibilityHidden(true)

                    Text("Choose what to export")
                        .achooTypography(BrandType.hero)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, BrandSpace.page)
                    Text("Medication history is always included. Choose which check-in details to add to your PDF.")
                        .achooTypography(BrandType.lead)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, BrandSpace.small)

                    VStack(spacing: 0) {
                        choice("Mood", detail: "Mood ratings from your check-ins", symbol: "face.smiling", isOn: $details.mood)
                        hairline
                        choice("Symptoms", detail: "Symptoms logged in your check-ins", symbol: "waveform.path.ecg", isOn: $details.symptoms)
                        hairline
                        choice("Notes", detail: "Personal notes you've written", symbol: "doc.text", isOn: $details.notes)
                    }
                    .settingsCard()
                    .padding(.top, BrandSpace.page)

                    Text("Unchecked details won't appear in this PDF.")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                        .padding(.top, BrandSpace.medium)
                }
                .padding(.horizontal, BrandSpace.page)
                .padding(.bottom, BrandSpace.page)
            }
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Continue") { goesOn = true }
                    .accessibilityIdentifier("export.continue")
            }
        }
        .navigationDestination(isPresented: $goesOn) {
            ExportHistoryScreen(details: details, onFinish: onFinish)
                .toolbar(.hidden, for: .navigationBar)
                .navigationBarBackButtonHidden(true)
        }
    }

    private var hairline: some View {
        Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
    }

    private func choice(_ title: String, detail: String, symbol: String, isOn: Binding<Bool>) -> some View {
        Button {
            Haptics.play(.select)
            isOn.wrappedValue.toggle()
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .foregroundStyle(BrandColor.accentDeep)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).achooTypography(BrandType.fieldValue)
                    Text(detail)
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                Spacer(minLength: BrandSpace.small)
                Checkbox(isOn: isOn.wrappedValue)
                    .padding(.top, 9)
            }
            .padding(.horizontal, BrandSpace.medium)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn.wrappedValue ? [.isButton, .isSelected] : .isButton)
        .accessibilityValue(isOn.wrappedValue ? "Included" : "Not included")
    }
}

/// "Export complete": shown once the share sheet closes. Sums up what went
/// into the PDF and leads back to Home.
struct ExportDoneScreen: View {
    let interval: DateInterval
    let details: ExportDetails
    let onFinish: () -> Void

    private var included: String {
        var parts = ["Medication history"]
        if details.mood { parts.append("Mood") }
        if details.symptoms { parts.append("Symptoms") }
        if details.notes { parts.append("Notes") }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(BrandColor.accentWash)
                    .frame(width: 88, height: 88)
                    .overlay {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(BrandColor.accent)
                    }
                    .accessibilityHidden(true)
                    .padding(.top, 72)

                Text("Export complete")
                    .achooTypography(BrandType.hero)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, BrandSpace.page)
                Text("Your medication history PDF is ready. It only goes to the people and apps you chose.")
                    .achooTypography(BrandType.lead)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BrandSpace.small)
                    .padding(.horizontal, BrandSpace.small)

                VStack(spacing: 0) {
                    line("calendar", "From", interval.start.formatted(.dateTime.month(.abbreviated).day().year()))
                    Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                    line("calendar", "To", interval.end.formatted(.dateTime.month(.abbreviated).day().year()))
                    Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                    line("doc.text", "Included", included)
                    Rectangle().fill(BrandColor.cardBorder).frame(height: 1)
                    line("person", "Patient", SampleProfile.name)
                }
                .settingsCard()
                .padding(.top, BrandSpace.page)
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.bottom, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FooterBar {
                PrimaryButton("Back to Home") { onFinish() }
                    .accessibilityIdentifier("export.home")
            }
        }
        .onAppear { Haptics.play(.success) }
    }

    private func line(_ symbol: String, _ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .frame(width: 20)
            Text(label)
                .achooTypography(BrandType.metadata)
                .foregroundStyle(DS.Colour.inkSecondary)
            Spacer(minLength: BrandSpace.small)
            Text(value)
                .achooTypography(BrandType.fieldValue)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, BrandSpace.medium)
        .padding(.vertical, 18)
        .accessibilityElement(children: .combine)
    }
}
