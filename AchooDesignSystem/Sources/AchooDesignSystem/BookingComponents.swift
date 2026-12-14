import SwiftUI

public struct AchooChoiceCard: View {
    private let title: String
    private let detail: String
    private let icon: AchooIcon
    private let selected: Bool
    private let action: () -> Void

    public init(_ title: String, detail: String, icon: AchooIcon, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.icon = icon
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: S.small) {
                icon.view(size: 22).frame(width: 40, height: 40)
                    .background(C.quiet, in: RoundedRectangle(cornerRadius: R.tile))
                VStack(alignment: .leading, spacing: S.micro) {
                    AchooText(title, T.fieldValue)
                    AchooText(detail, T.reading, color: C.supporting)
                }
                Spacer(minLength: 0)
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 20)).foregroundStyle(selected ? C.ink : C.controlBorder)
                    .accessibilityHidden(true)
            }
            .padding(S.providerInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? C.successSurface : C.card, in: RoundedRectangle(cornerRadius: R.card))
            .overlay { RoundedRectangle(cornerRadius: R.card).strokeBorder(selected ? C.controlBorder : C.cardBorder) }
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct AchooChoiceChip: View {
    private let title: String
    private let selected: Bool
    private let action: () -> Void

    public init(_ title: String, selected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            AchooText(title, T.medium)
                .padding(.horizontal, S.controlInset)
                .frame(minHeight: D.compactAction)
                .background(selected ? C.accent : C.card, in: Rectangle())
                .overlay { Rectangle().strokeBorder(selected ? C.accent : C.controlBorder) }
                .frame(minHeight: D.touch).contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

public struct AchooInsuranceCarrier: Identifiable, Sendable {
    public enum Artwork: String, Sendable { case aetna, united, cigna }

    public let id: String
    public let name: String
    public let artwork: Artwork?

    public init(id: String, name: String, artwork: Artwork? = nil) {
        self.id = id
        self.name = name
        self.artwork = artwork
    }
}

public struct AchooInsurancePicker: View {
    private let featured: [AchooInsuranceCarrier]
    private let carriers: [AchooInsuranceCarrier]
    private let onSelect: (AchooInsuranceCarrier) -> Void
    private let onManualEntry: () -> Void
    private let onSelfPay: () -> Void
    private let onClose: () -> Void
    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(featured: [AchooInsuranceCarrier], carriers: [AchooInsuranceCarrier],
                onSelect: @escaping (AchooInsuranceCarrier) -> Void, onManualEntry: @escaping () -> Void,
                onSelfPay: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.featured = featured
        self.carriers = carriers
        self.onSelect = onSelect
        self.onManualEntry = onManualEntry
        self.onSelfPay = onSelfPay
        self.onClose = onClose
    }

    private var uniqueCarriers: [AchooInsuranceCarrier] {
        var seen = Set<String>()
        return (featured + carriers).filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public var body: some View {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = term.isEmpty ? uniqueCarriers : uniqueCarriers.filter { $0.name.localizedStandardContains(term) }
        ScrollView {
            VStack(alignment: .leading, spacing: S.medium) {
                AchooIconButton("Close", action: onClose)
                AchooText("Add insurance", T.sheet).accessibilityAddTraits(.isHeader)
                AchooSearchField("Search all insurance providers", query: $query, height: 54)
                if term.isEmpty && !featured.isEmpty {
                    AchooText("Or select from featured ones", T.medium)
                    AchooAction("Add yours", style: .quiet, icon: .arrow, action: onManualEntry)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: S.compact),
                                             count: typeSize.isAccessibilitySize ? 1 : 2), spacing: S.compact) {
                        ForEach(featured) { carrier in
                            Button { onSelect(carrier) } label: {
                                HStack(spacing: S.compact) {
                                    Circle().fill(C.card)
                                        .overlay { Circle().strokeBorder(C.cardBorder) }
                                        .overlay {
                                            if let artwork = carrier.artwork {
                                                Image("achoo-" + artwork.rawValue, bundle: .module)
                                                    .resizable().scaledToFit().frame(width: 36, height: 36)
                                            }
                                        }
                                        .frame(width: 48, height: 48).accessibilityHidden(true)
                                    AchooText(carrier.name, T.footnote)
                                    Spacer(minLength: 0)
                                }
                                .padding(S.compact)
                                .frame(minHeight: 78)
                                .background(C.quiet, in: RoundedRectangle(cornerRadius: R.search))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(AchooPressStyle())
                        }
                    }
                }
                if results.isEmpty {
                    AchooText("No matching insurance providers", T.section)
                    AchooAction("Add yours", style: .quiet, icon: .arrow, action: onManualEntry)
                } else {
                    AchooText(term.isEmpty ? "All insurance providers" : "Matching providers", T.medium)
                    VStack(spacing: 0) {
                        ForEach(results) { carrier in
                            Button { onSelect(carrier) } label: {
                                HStack { AchooText(carrier.name); Spacer(); AchooIcon.chevron.view(size: 14) }
                                    .frame(minHeight: D.time).contentShape(Rectangle())
                            }
                            .buttonStyle(AchooPressStyle())
                            Rectangle().fill(C.cardBorder).frame(height: 1).accessibilityHidden(true)
                        }
                    }
                }
            }
            .padding(S.sheetInset)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AchooAction("I’m paying for myself", style: .outline, compact: true, action: onSelfPay)
                .padding(S.small).background(C.sheet)
        }
        .background(C.sheet)
        .clipShape(RoundedRectangle(cornerRadius: R.sheet))
        .frame(maxWidth: D.sheetWidth)
    }
}

public struct AchooInsuranceForm<Photos: View>: View {
    @Binding private var company: String
    @Binding private var memberID: String
    private let photos: Photos
    private let onSave: () -> Void

    public init(company: Binding<String>, memberID: Binding<String>,
                onSave: @escaping () -> Void, @ViewBuilder photos: () -> Photos) {
        _company = company
        _memberID = memberID
        self.onSave = onSave
        self.photos = photos()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: S.section) {
            AchooCard(inset: S.providerInset) {
                VStack(alignment: .leading, spacing: S.panel) {
                    AchooText("Insurance Card", T.fieldValue).accessibilityAddTraits(.isHeader)
                    AchooField("Insurance company", prompt: "Enter insurance company", value: $company)
                    AchooField("Member ID", prompt: "Enter member ID", value: $memberID)
                }
            }
            photos
            AchooAction("Save insurance", action: onSave)
                .disabled([company, memberID].contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        }
    }
}

public extension AchooInsuranceForm where Photos == EmptyView {
    init(company: Binding<String>, memberID: Binding<String>, onSave: @escaping () -> Void) {
        self.init(company: company, memberID: memberID, onSave: onSave) { EmptyView() }
    }
}

public struct AchooParentSupportCard: View {
    private let contact: String?
    private let onEdit: () -> Void

    public init(contact: String? = nil, onEdit: @escaping () -> Void) {
        self.contact = contact
        self.onEdit = onEdit
    }

    public var body: some View {
        AchooCard(inset: S.medium, radius: R.provider, shadow: false) {
            VStack(alignment: .leading, spacing: S.panel) {
                AchooText("Parent support", T.section).accessibilityAddTraits(.isHeader)
                VStack(spacing: S.small) {
                    AchooIcon.parent.view(size: 28)
                        .frame(width: 48, height: 48).background(C.successSurface, in: Circle())
                        .accessibilityHidden(true)
                    if let contact { AchooText(contact, T.fieldValue).multilineTextAlignment(.center) }
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: S.small) {
                    AchooText("Invite someone you trust to help prepare for the visit.", T.guidance, color: C.supporting)
                    AchooAction(contact == nil ? "Add parent" : "Edit parent",
                                style: contact == nil ? .dark : .primary, icon: .parentArrow, action: onEdit)
                }
                .padding(S.medium)
                .background(C.quiet, in: RoundedRectangle(cornerRadius: R.field))
            }
        }
    }
}

public struct AchooDoctorNote: View {
    @Binding private var note: String
    private let label: String
    @ScaledMetric(relativeTo: .body) private var size = 14.0

    public init(_ label: String = "Note for your doctor", note: Binding<String>) {
        _note = note
        self.label = label
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $note)
                .font(Font(AchooFonts.font(T.body, scaledSize: size)))
                .foregroundStyle(C.ink)
                .scrollContentBackground(.hidden)
                .accessibilityLabel(label)
            if note.isEmpty {
                AchooText(label, T.body, color: C.supporting)
                    .padding(.top, S.tight).padding(.leading, 5)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .padding(S.medium)
        .frame(minHeight: 180)
        .background(C.card, in: RoundedRectangle(cornerRadius: R.summary))
    }
}

public struct AchooReviewCard<Details: View>: View {
    private let title: String
    private let onEdit: (() -> Void)?
    private let details: Details

    public init(_ title: String, onEdit: (() -> Void)? = nil, @ViewBuilder details: () -> Details) {
        self.title = title
        self.onEdit = onEdit
        self.details = details()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: S.controlInset) {
            AchooText(title, T.sectionTight).accessibilityAddTraits(.isHeader)
            AchooCard(inset: S.appointmentInset, shadow: false) {
                HStack(alignment: .top, spacing: S.small) {
                    details
                    Spacer(minLength: 0)
                    if let onEdit {
                        AchooAction("Edit", style: .quiet, compact: true, fullWidth: false, action: onEdit)
                            .accessibilityLabel("Edit " + title)
                    }
                }
            }
        }
    }
}

public struct AchooConfirmationActions: View {
    public enum Option: String, CaseIterable, Sendable {
        case calendar = "Add to calendar"
        case directions = "Get directions"
        case message = "Send message"
        case coverage = "View insurance details"

        var icon: AchooIcon {
            switch self {
            case .calendar: .calendar
            case .directions: .directions
            case .message: .message
            case .coverage: .coverage
            }
        }
    }

    private let options: [Option]
    private let onSelect: (Option) -> Void

    public init(options: [Option] = Option.allCases, onSelect: @escaping (Option) -> Void) {
        self.options = options
        self.onSelect = onSelect
    }

    public var body: some View {
        AchooCard(inset: S.appointmentInset, shadow: false) {
            VStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    Button { onSelect(option) } label: {
                        HStack(spacing: S.small) {
                            option.icon.view(size: 20).frame(width: 37, height: 37)
                                .background(C.quiet, in: Circle())
                            AchooText(option.rawValue)
                            Spacer(minLength: 0)
                            AchooIcon.chevron.view(size: 14)
                        }
                        .frame(minHeight: 57).contentShape(Rectangle())
                    }
                    .buttonStyle(AchooPressStyle())
                }
            }
        }
    }
}
