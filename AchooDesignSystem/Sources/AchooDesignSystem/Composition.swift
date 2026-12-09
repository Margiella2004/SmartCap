import SwiftUI

public struct AchooPageTitle: View {
    private let title: String
    private let subtitle: String?
    private let typography: AchooTypeToken

    public init(_ title: String, subtitle: String? = nil,
                typography: AchooTypeToken = AchooTokens.Typography.hero) {
        self.title = title
        self.subtitle = subtitle
        self.typography = typography
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: S.medium) {
            AchooText(title, typography).accessibilityAddTraits(.isHeader)
            if let subtitle { AchooText(subtitle, T.lead, color: C.supporting) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct AchooHelpCard<Content: View>: View {
    private let title: String
    private let content: Content
    @Binding private var isExpanded: Bool

    public init(_ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        _isExpanded = isExpanded
    }

    public var body: some View {
        AchooCard(shadow: false) {
            DisclosureGroup(isExpanded: $isExpanded) {
                content.padding(.top, S.small)
            } label: {
                AchooText(title, T.strong).frame(minHeight: D.touch)
            }
            .tint(C.ink)
        }
    }
}

public struct AchooTemplateTile: View {
    private let title: String
    private let detail: String
    private let icon: AchooIcon
    private let selected: Bool
    private let onSelect: () -> Void

    public init(_ title: String, detail: String, icon: AchooIcon = .calendar,
                selected: Bool, onSelect: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.icon = icon
        self.selected = selected
        self.onSelect = onSelect
    }

    public var body: some View {
        Button(action: onSelect) {
            HStack(spacing: S.small) {
                icon.view(size: 22).frame(width: 40, height: 40)
                    .background(C.successSurface, in: RoundedRectangle(cornerRadius: R.tile))
                VStack(alignment: .leading, spacing: S.micro) {
                    AchooText(title, T.strong)
                    AchooText(detail, T.metadata, color: C.supporting)
                }
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? C.ink : C.controlBorder).accessibilityHidden(true)
            }
            .padding(.horizontal, S.medium).padding(.vertical, S.tight)
            .frame(minHeight: 80)
            .background(selected ? C.successSurface : C.card, in: RoundedRectangle(cornerRadius: R.search))
            .overlay { RoundedRectangle(cornerRadius: R.search).strokeBorder(selected ? C.controlBorder : C.cardBorder) }
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct AchooPhotoPair: View {
    private let front: Image?
    private let back: Image?
    private let onSelect: (Side) -> Void

    public enum Side: String, Sendable { case front = "Front", back = "Back" }

    public init(front: Image? = nil, back: Image? = nil, onSelect: @escaping (Side) -> Void) {
        self.front = front
        self.back = back
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: S.micro) {
            well(.front, photo: front)
            well(.back, photo: back)
        }
    }

    private func well(_ side: Side, photo: Image?) -> some View {
        Button { onSelect(side) } label: {
            Group {
                if let photo { photo.resizable().scaledToFit().frame(maxHeight: 123) }
                else {
                    VStack(spacing: S.tight) {
                        Image(systemName: "camera").font(.system(size: 20))
                        AchooText(side.rawValue, T.footnote)
                    }.foregroundStyle(C.ink)
                }
            }
            .frame(maxWidth: .infinity).frame(minHeight: 123)
            .background(C.track, in: RoundedRectangle(cornerRadius: R.tile))
            .contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityLabel((photo == nil ? "Add " : "Replace ") + side.rawValue.lowercased() + " insurance card photo")
    }
}

public struct AchooParentDetails<Preferences: View>: View {
    @Binding private var name: String
    @Binding private var phone: String
    @Binding private var email: String
    private let showValidation: Bool
    private let onSave: () -> Void
    private let preferences: Preferences

    public init(name: Binding<String>, phone: Binding<String>, email: Binding<String>,
                showValidation: Bool = false, onSave: @escaping () -> Void,
                @ViewBuilder preferences: () -> Preferences) {
        _name = name
        _phone = phone
        _email = email
        self.showValidation = showValidation
        self.onSave = onSave
        self.preferences = preferences()
    }

    public var body: some View {
        let hasContact = [phone, email].contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        VStack(alignment: .leading, spacing: S.section) {
            AchooPageTitle("Parent details", subtitle: "Add a trusted person and choose what to share.", typography: T.sheet)
            VStack(spacing: S.medium) {
                AchooField("First name", value: $name)
                AchooField("Phone number", value: $phone).keyboardType(.phonePad)
                AchooField("Email address", value: $email,
                           error: showValidation && !hasContact ? "Enter a phone number or email address." : nil)
                    .keyboardType(.emailAddress).textInputAutocapitalization(.never)
            }
            preferences
            AchooAction("Prepare invitation", action: onSave)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !hasContact)
        }
    }
}

public struct AchooInvitationCard: View {
    private let contact: String
    private let onCopy: () -> Void
    private let onClose: () -> Void

    public init(contact: String, onCopy: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.contact = contact
        self.onCopy = onCopy
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: S.medium) {
            HStack { Spacer(); AchooIconButton("Close", action: onClose) }
            AchooIcon.parent.view(size: 48)
            AchooText("Invitation ready", T.section).accessibilityAddTraits(.isHeader)
            AchooText(contact, T.reading, color: C.supporting)
            AchooAction("Copy invitation", action: onCopy)
        }
        .multilineTextAlignment(.center)
        .padding(S.financeInset)
        .frame(maxWidth: D.sheetWidth)
        .background(C.paper, in: RoundedRectangle(cornerRadius: R.sheet))
    }
}

public struct AchooConfirmationHero: View {
    private let title: String
    private let detail: String
    private let portrait: Image?
    private let onClose: () -> Void

    public init(_ title: String = "Appointment booked!", detail: String,
                portrait: Image? = nil, onClose: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.portrait = portrait
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: S.medium) {
            HStack { Spacer(); AchooIconButton("Return home", action: onClose) }
            Circle().strokeBorder(C.card, lineWidth: 3)
                .overlay {
                    if let portrait {
                        portrait.resizable().scaledToFill().frame(width: 96, height: 96).clipShape(Circle())
                    }
                }
                .frame(width: 102, height: 102).accessibilityHidden(true)
            AchooText(title, T.hero).accessibilityAddTraits(.isHeader)
            AchooText(detail, T.lead, color: C.supporting)
            Spacer(minLength: S.page)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, S.page)
        .frame(minHeight: 346)
        .frame(maxWidth: .infinity)
    }
}
