import SwiftUI

public struct AchooClinician: Sendable {
    public var name: String
    public var detail: String
    public var portrait: Image?

    public init(name: String, detail: String, portrait: Image? = nil) {
        self.name = name
        self.detail = detail
        self.portrait = portrait
    }
}

public struct AchooClinicianRow: View {
    private let clinician: AchooClinician
    private let size: CGFloat

    public init(_ clinician: AchooClinician, compact: Bool = false) {
        self.clinician = clinician
        size = compact ? D.smallClinician : D.clinician
    }

    public var body: some View {
        HStack(spacing: size == D.smallClinician ? S.tight : S.small) {
            Group {
                if let portrait = clinician.portrait { portrait.resizable().scaledToFill() }
                else { Color.clear }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: R.selector))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: S.micro) {
                AchooText(clinician.name, size == D.smallClinician ? T.badge : T.fieldValue)
                AchooText(clinician.detail, T.metadata, color: C.supporting)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

public struct AchooHomeSearch: View {
    @Binding private var query: String
    @Environment(\.dynamicTypeSize) private var typeSize
    private let location: String
    private let insurance: String
    private let insuranceSaved: Bool
    private let compact: Bool
    private let onLocation: () -> Void
    private let onInsurance: () -> Void
    private let onSearch: () -> Void

    public init(query: Binding<String>, location: String, insurance: String,
                insuranceSaved: Bool = false, compact: Bool = false,
                onLocation: @escaping () -> Void, onInsurance: @escaping () -> Void,
                onSearch: @escaping () -> Void) {
        _query = query
        self.location = location
        self.insurance = insurance
        self.insuranceSaved = insuranceSaved
        self.compact = compact
        self.onLocation = onLocation
        self.onInsurance = onInsurance
        self.onSearch = onSearch
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? S.tight : S.small) {
            AchooSearchField("Search for care", query: $query, compact: compact)
                .onSubmit(onSearch)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: S.tight) { options }
            } else if compact {
                HStack(spacing: S.tight) { options }
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: S.compact),
                    GridItem(.flexible(), spacing: 0)
                ], spacing: S.compact) { options }
            }
            if !compact {
                AchooAction("Find care", icon: .arrow, action: onSearch)
                    .padding(.top, S.segment)
            }
        }
    }

    @ViewBuilder private var options: some View {
        option("Location", value: location, icon: .location, saved: false, action: onLocation)
        option("Insurance", value: insurance, icon: .insurance, saved: insuranceSaved, action: onInsurance)
    }

    private func option(_ title: String, value: String, icon: AchooIcon, saved: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: compact ? .center : .lastTextBaseline, spacing: S.tight) {
                icon.view(size: 20)
                VStack(alignment: .leading, spacing: 0) {
                    if !compact { AchooText(title, T.searchLabel, color: C.fieldLabel) }
                    AchooText(value, compact ? T.medium : T.fieldValue)
                }
                if saved && !compact {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(C.success)
                }
            }
            .padding(.horizontal, S.small)
            .padding(.vertical, S.micro)
            .frame(maxWidth: compact ? nil : .infinity, alignment: .leading)
            .frame(minHeight: compact ? D.compactAction : D.searchOption)
            .background(C.card, in: RoundedRectangle(cornerRadius: R.search))
            .overlay { RoundedRectangle(cornerRadius: R.search).strokeBorder(C.controlBorder) }
            .frame(minHeight: D.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityLabel(title + ", " + value)
        .accessibilityValue(saved ? "Details saved" : "")
    }
}

public enum AchooAppointmentState: String, Sendable {
    case booked = "Booked"
    case important = "Important"
    case ready = "All set"
}

public struct AchooAppointmentCard: View {
    private let clinician: AchooClinician
    private let state: AchooAppointmentState
    private let progress: Int
    private let guidance: String?
    private let open: () -> Void
    private let documents: (() -> Void)?

    public init(clinician: AchooClinician, state: AchooAppointmentState, completedSteps: Int,
                guidance: String? = nil, onOpen: @escaping () -> Void, onDocuments: (() -> Void)? = nil) {
        self.clinician = clinician
        self.state = state
        self.progress = completedSteps
        self.guidance = guidance
        self.open = onOpen
        self.documents = onDocuments
    }

    public var body: some View {
        AchooCard(inset: S.appointmentInset) {
            VStack(alignment: .leading, spacing: S.medium) {
                HStack {
                    AchooBadge(state.rawValue, tone: state == .important ? .warning : .positive,
                               icon: state == .important ? .important : nil)
                    Spacer()
                    AchooIconButton("Appointment details", icon: .open, action: open)
                }
                AchooClinicianRow(clinician)
                AchooProgressSteps(["Booked", "Documents", "Ready"], completed: progress)
                    .padding(.top, S.segment)
                if let guidance {
                    VStack(alignment: .leading, spacing: S.tight) {
                        HStack(spacing: S.tight) {
                            if state == .important { AchooIcon.important.view(size: 17) }
                            AchooText(state == .ready ? "Ready for your visit" :
                                      state == .important ? "Documents needed before your visit" : "Missing documents",
                                      T.medium, color: state == .important ? C.warningInk : C.ink)
                        }
                        AchooText(guidance, T.guidance, color: state == .important ? C.warningInk : C.supporting)
                        if let documents {
                            AchooAction("View documents", style: .dark, compact: true,
                                        fullWidth: false, action: documents)
                        }
                    }
                    .padding(S.medium)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(state == .important ? C.warning : state == .ready ? C.successSurface : C.quiet,
                                in: RoundedRectangle(cornerRadius: R.search))
                }
            }
        }
    }
}

public struct AchooEmptyAppointmentCard: View {
    private let onSchedule: () -> Void
    public init(onSchedule: @escaping () -> Void) { self.onSchedule = onSchedule }

    public var body: some View {
        AchooCard {
            VStack(spacing: S.section) {
                AchooText("Schedule your first appointment", T.welcome)
                    .multilineTextAlignment(.center)
                AchooAction("Schedule appointment", style: .dark, compact: true,
                            fullWidth: false, action: onSchedule)
            }
            .frame(minHeight: 343).frame(maxWidth: .infinity)
        }
    }
}

public enum AchooTaskState: Sendable { case pending, complete }

public struct AchooTaskRow: View {
    private let title: String
    private let state: AchooTaskState
    private let clinician: AchooClinician?
    private let icon: AchooIcon?
    private let onOpen: () -> Void

    public init(_ title: String, state: AchooTaskState, clinician: AchooClinician? = nil,
                icon: AchooIcon? = nil, onOpen: @escaping () -> Void) {
        self.title = title
        self.state = state
        self.clinician = clinician
        self.icon = icon
        self.onOpen = onOpen
    }

    public var body: some View {
        Button(action: onOpen) {
            AchooCard(inset: S.appointmentInset, shadow: false) {
                VStack(alignment: .leading, spacing: S.small) {
                    if let clinician { AchooClinicianRow(clinician, compact: true) }
                    HStack(spacing: S.tight) {
                        if state == .pending, let icon {
                            icon.image.renderingMode(.template).resizable().scaledToFit()
                                .padding(S.tight).frame(width: 36, height: 36)
                                .foregroundStyle(C.card).background(C.supporting, in: RoundedRectangle(cornerRadius: R.tile))
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            AchooText(title, T.strong)
                            AchooText(state == .complete ? "Completed" : "Not started", T.footnote, color: C.supporting)
                        }
                        Spacer(minLength: S.micro)
                        AchooBadge(state == .complete ? "Done" : "To do", tone: state == .complete ? .positive : .pending)
                        AchooIcon.chevron.view(size: 16)
                    }
                }
            }
        }
        .buttonStyle(AchooPressStyle())
    }
}

public struct AchooDateOption: Identifiable, Sendable {
    public let id: String
    public let weekday: String
    public let date: String
    public let detail: String?
    public let available: Bool

    public init(id: String, weekday: String, date: String, detail: String? = nil, available: Bool = true) {
        self.id = id
        self.weekday = weekday
        self.date = date
        self.detail = detail
        self.available = available
    }
}

public struct AchooDateStrip: View {
    private let days: [AchooDateOption]
    @Binding private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(days: [AchooDateOption], selected: Binding<String?>) {
        self.days = days
        _selected = selected
    }

    public var body: some View {
        let columns = Array(repeating: GridItem(.flexible(minimum: 44), spacing: S.tight),
                            count: max(1, min(days.count, typeSize.isAccessibilitySize ? 2 : 5)))
        LazyVGrid(columns: columns, spacing: S.tight) {
            ForEach(days) { day in
                Button { selected = day.id } label: {
                    VStack(spacing: S.micro) {
                        AchooText(day.weekday, T.availability)
                        AchooText(day.date, T.badge)
                        if let detail = day.detail { AchooText(detail, T.availability, color: C.supporting) }
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, S.micro)
                    .frame(maxWidth: .infinity, minHeight: D.day)
                    .background(selected == day.id ? C.accent : day.available ? C.card : C.quiet,
                                in: RoundedRectangle(cornerRadius: R.field))
                    .overlay { RoundedRectangle(cornerRadius: R.field).strokeBorder(C.cardBorder) }
                }
                .buttonStyle(AchooPressStyle())
                .disabled(!day.available)
                .accessibilityAddTraits(selected == day.id ? .isSelected : [])
            }
        }
    }
}

public struct AchooTimeGrid: View {
    private let times: [String]
    @Binding private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(times: [String], selected: Binding<String?>) {
        self.times = times
        _selected = selected
    }

    public var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: S.compact),
                                 count: typeSize.isAccessibilitySize ? 2 : 3), spacing: S.compact) {
            ForEach(times, id: \.self) { time in
                Button { selected = time } label: {
                    AchooText(time, T.medium).padding(.horizontal, S.micro)
                        .frame(maxWidth: .infinity, minHeight: D.time)
                        .background(selected == time ? C.accent : C.card, in: RoundedRectangle(cornerRadius: R.field))
                        .overlay { RoundedRectangle(cornerRadius: R.field).strokeBorder(C.cardBorder) }
                }
                .buttonStyle(AchooPressStyle())
                .accessibilityAddTraits(selected == time ? .isSelected : [])
            }
        }
    }
}

public struct AchooProviderCard: View {
    private let clinician: AchooClinician
    private let address: String
    private let coverage: String
    private let availability: String
    private let days: [AchooDateOption]
    @Binding private var selected: String?
    private let onViewTimes: () -> Void

    public init(clinician: AchooClinician, address: String, coverage: String, availability: String,
                days: [AchooDateOption], selected: Binding<String?>, onViewTimes: @escaping () -> Void) {
        self.clinician = clinician
        self.address = address
        self.coverage = coverage
        self.availability = availability
        self.days = days
        _selected = selected
        self.onViewTimes = onViewTimes
    }

    public var body: some View {
        AchooCard(inset: S.providerInset, radius: R.provider) {
            VStack(alignment: .leading, spacing: S.small) {
                AchooClinicianRow(clinician)
                AchooText(address, T.progress, color: C.supporting)
                Label { AchooText(coverage, T.progress, color: C.supporting) } icon: { AchooIcon.coverage.view(size: 15) }
                Rectangle().fill(C.cardBorder).frame(height: 1).accessibilityHidden(true)
                HStack {
                    AchooText("Next available", T.badge)
                    Spacer()
                    AchooText(availability, T.progress, color: C.supporting)
                }
                AchooDateStrip(days: days, selected: $selected)
                AchooAction("View all times", style: .outline, icon: .arrow, compact: true, action: onViewTimes)
            }
        }
    }
}
