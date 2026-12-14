import AchooDesignSystem
import CoreLocation
import MapKit
import SwiftUI

// Phase 3: how refills happen, then which pharmacy. The same screens run in
// onboarding (as routes) and from Home or Settings (in `RefillSetupFlow`).

// MARK: #6 How do you get your refills?

struct RefillMethodScreen: View {
    @Environment(OnboardingModel.self) private var model
    /// Onboarding's Skip, top right. `nil` hides it.
    var onSkip: (() -> Void)?
    /// A place was picked in "Find your pharmacy": show the results.
    let onArea: (String) -> Void

    @State private var selection: RefillMethod?
    @State private var showsExplainer = false
    @State private var showsSearch = false
    /// The explainer closed with a choice: open the search next.
    @State private var searchAfterExplainer = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OnboardingTitle(
                    title: "How do you get refills?",
                    message: "We'll remind you either way."
                )
                VStack(spacing: BrandSpace.small) {
                    ForEach(RefillMethod.allCases) { method in
                        methodCard(method)
                    }
                }
                .padding(.top, BrandSpace.page)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, BrandSpace.tight)
            .padding(.bottom, BrandSpace.page)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton("Next") { next() }
                .disabled(selection == nil)
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.tight)
                .background(BrandColor.paper)
                .accessibilityIdentifier("refillMethod.next")
        }
        .skipButton(onSkip)
        .foregroundStyle(DS.Colour.ink)
        .background { AchooBackdrop(.workflow) }
        .onAppear { selection = selection ?? model.refillPlan.method }
        .sheet(isPresented: $showsExplainer, onDismiss: {
            if searchAfterExplainer {
                searchAfterExplainer = false
                showsSearch = true
            }
        }) {
            AutoRefillExplainer {
                model.log.record("auto_refill_explainer", ["choice": "got_it"])
                searchAfterExplainer = true
                showsExplainer = false
            }
        }
        .sheet(isPresented: $showsSearch) {
            PharmacySearchSheet { area in
                showsSearch = false
                Task {
                    try? await Task.sleep(for: .seconds(0.35))
                    onArea(area)
                }
            }
            .presentationDetents([.large])
            .presentationCornerRadius(BrandRadius.sheet)
            .presentationDragIndicator(.visible)
        }
    }

    /// Tonal's goal cards: a bold title and one line, a radio on the right.
    /// The chosen card fills with purple; the others stay quiet grey.
    private func methodCard(_ method: RefillMethod) -> some View {
        let isSelected = selection == method
        let ink = isSelected ? BrandColor.onBrand : DS.Colour.ink
        return Button {
            Haptics.play(.select)
            selection = method
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(method.title).achooTypography(BrandType.fieldValue).foregroundStyle(ink)
                    Text(method.detail)
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(isSelected ? BrandColor.onBrandSecondary : DS.Colour.inkSecondary)
                }
                Spacer(minLength: BrandSize.touch)
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? BrandColor.onBrand : DS.Colour.inkTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, BrandSpace.panel)
            .frame(minHeight: 84)
            .background(isSelected ? BrandColor.accent : BrandColor.quiet,
                        in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .animation(DS.Motion.fadeQuick, value: isSelected)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("refillMethod.\(method.rawValue)")
        // The ⓘ sits beside the radio with its own tap area, so it never selects the card.
        .overlay(alignment: .trailing) {
            if method == .auto {
                InfoTip(title: RefillCopy.autoRefillTerm, text: RefillCopy.autoRefillDefinition,
                        color: isSelected ? BrandColor.onBrand : DS.Colour.inkSecondary)
                    .padding(.trailing, 48)
            }
        }
    }

    private func next() {
        guard let selection else { return }
        model.chooseRefillMethod(selection)
        if selection == .auto {
            showsExplainer = true
        } else {
            showsSearch = true
        }
    }
}

// MARK: #7 Auto refill explainer

/// Laid out like Saily's auto top-up sheet: ✕ and a small title at the top,
/// an art panel, a centred title and one line, a card of three icons, a card
/// of three short rows, then one button pinned at the bottom.
struct AutoRefillExplainer: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(RefillCopy.autoRefillTerm)
                    .achooTypography(BrandType.strong)
                    .foregroundStyle(DS.Colour.ink)
                HStack {
                    Button {
                        Haptics.play(.buttonPress)
                        onDone()
                    } label: {
                        HL.close.view(size: 16)
                            .foregroundStyle(DS.Colour.ink)
                            .frame(width: 40, height: 40)
                            .background(BrandColor.card, in: Circle())
                            .frame(width: BrandSize.touch, height: BrandSize.touch)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityLabel("Close")
                    .accessibilityIdentifier("sheet.close")
                    Spacer()
                }
            }
            .padding(.horizontal, BrandSpace.small)
            .padding(.top, BrandSpace.medium)

            ScrollView {
                VStack(spacing: BrandSpace.medium) {
                    ArtPanel(name: "art.refill.auto")
                        .frame(height: 170)
                        .background(BrandColor.accentWash, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))

                    VStack(spacing: BrandSpace.tight) {
                        Text(RefillCopy.explainerTitle)
                            .achooTypography(BrandType.sheet)
                            .foregroundStyle(DS.Colour.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(RefillCopy.explainerBody)
                            .achooTypography(BrandType.body)
                            .foregroundStyle(DS.Colour.inkSecondary)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, BrandSpace.small)
                    .padding(.vertical, BrandSpace.tight)

                    card(title: "How it works") {
                        HStack(alignment: .top, spacing: BrandSpace.tight) {
                            ForEach(RefillCopy.howItWorks, id: \.title) { step in
                                VStack(spacing: BrandSpace.tight) {
                                    iconCircle(step.symbol)
                                    Text(step.title)
                                        .achooTypography(BrandType.metadata)
                                        .foregroundStyle(DS.Colour.ink)
                                        .multilineTextAlignment(.center)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }

                    card(title: "Good to know") {
                        VStack(alignment: .leading, spacing: BrandSpace.medium) {
                            ForEach(RefillCopy.goodToKnow, id: \.title) { row in
                                HStack(spacing: BrandSpace.small) {
                                    iconCircle(row.symbol)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(row.title).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                                        Text(row.detail).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
                .padding(.horizontal, BrandSpace.medium)
                .padding(.top, BrandSpace.tight)
                .padding(.bottom, BrandSpace.page)
            }
            .scrollIndicators(.hidden)

            PrimaryButton("Got it", action: onDone)
                .accessibilityIdentifier("explainer.done")
                .padding(.horizontal, BrandSpace.medium)
                .padding(.vertical, BrandSpace.small)
        }
        .background(BrandColor.paper)
        .presentationDetents([.large])
        .presentationCornerRadius(BrandRadius.sheet)
        .presentationBackground(BrandColor.paper)
        .presentationDragIndicator(.hidden)
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: BrandSpace.medium) {
            Text(title).achooTypography(BrandType.section).foregroundStyle(DS.Colour.ink)
            content()
        }
        .padding(BrandSpace.panel)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
    }

    private func iconCircle(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(BrandColor.accentDeep)
            .frame(width: 44, height: 44)
            .background(BrandColor.accentWash, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: #8 Find your pharmacy

/// Like Airbnb's "Where to?": an address or ZIP field, "Use my current
/// location" (the only thing here that asks for location) and suggestions.
struct PharmacySearchSheet: View {
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var completer = AddressCompleter()
    @State private var location = LocationAsker()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Text("Find your pharmacy")
                    .achooTypography(BrandType.strong)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    Spacer()
                    SheetCloseButton { dismiss() }
                }
            }
            .frame(height: BrandSize.touch)
            .padding(.horizontal, -BrandSpace.small)

            HStack(spacing: 10) {
                HL.mapPin.view(size: 18).foregroundStyle(DS.Colour.ink).accessibilityHidden(true)
                TextField("Address or ZIP code", text: $query)
                    .achooTypography(BrandType.body)
                    .textContentType(.fullStreetAddress)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($focused)
                    .onSubmit { if !query.isEmpty { onPick(query) } }
                    .accessibilityIdentifier("pharmacy.search")
            }
            .padding(.horizontal, BrandSpace.medium)
            .frame(height: 48)
            .background(BrandColor.card, in: Capsule())
            .overlay { Capsule().strokeBorder(focused ? DS.Colour.ink : BrandColor.cardBorder, lineWidth: focused ? 1.5 : 1) }
            .padding(.top, BrandSpace.medium)

            Button {
                Haptics.play(.buttonPress)
                location.ask()
                onPick("Current location")
            } label: {
                HStack(spacing: BrandSpace.tight) {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 13))
                        .rotationEffect(.degrees(45))
                        .accessibilityHidden(true)
                    Text("Use my current location")
                        .achooTypography(BrandType.metadata)
                        .underline()
                }
                .foregroundStyle(DS.Colour.ink)
                .frame(minHeight: BrandSize.touch)
                .padding(.horizontal, BrandSpace.micro)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, BrandSpace.micro)
            .accessibilityIdentifier("pharmacy.currentLocation")

            if !query.isEmpty {
                Rectangle().fill(DS.Colour.line).frame(height: 1)
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(suggestions, id: \.self) { suggestion in
                            Button {
                                Haptics.play(.select)
                                onPick(suggestion.title)
                            } label: {
                                HStack(spacing: BrandSpace.small) {
                                    HL.mapPin.view(size: 18)
                                        .foregroundStyle(DS.Colour.ink)
                                        .frame(width: 36, height: 36)
                                        .background(BrandColor.quiet, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.title).achooTypography(BrandType.body).foregroundStyle(DS.Colour.ink)
                                        if !suggestion.subtitle.isEmpty {
                                            Text(suggestion.subtitle).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .multilineTextAlignment(.leading)
                                .frame(minHeight: DS.Space.rowHeight)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(SettingsRowStyle())
                        }
                    }
                }
                .scrollDismissesKeyboard(.interactively)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
        .background(BrandColor.sheet)
        .foregroundStyle(DS.Colour.ink)
        .onChange(of: query) { _, value in completer.search(value) }
        .task {
            try? await Task.sleep(for: .seconds(0.4))
            focused = true
        }
    }

    /// The completer's answers, or the typed text when it has none (offline).
    private var suggestions: [AddressCompleter.Suggestion] {
        completer.results.isEmpty ? [.init(title: query, subtitle: "Search near here")] : completer.results
    }
}

/// Address suggestions from MapKit, on the device.
@MainActor
@Observable
final class AddressCompleter: NSObject, MKLocalSearchCompleterDelegate {
    struct Suggestion: Hashable, Sendable {
        var title: String
        var subtitle: String
    }

    var results: [Suggestion] = []
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.resultTypes = .address
        completer.delegate = self
    }

    func search(_ text: String) {
        if text.isEmpty { results = [] }
        completer.queryFragment = text
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let items = completer.results.prefix(6).map { Suggestion(title: $0.title, subtitle: $0.subtitle) }
        MainActor.assumeIsolated { results = items }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {}
}

/// Asks for "While using the app" location once. The prototype then uses a
/// made-up home, so no real location is read or kept.
@MainActor
@Observable
final class LocationAsker {
    @ObservationIgnored private let manager = CLLocationManager()

    func ask() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }
}

// MARK: #9 Pharmacy results

/// Like GoodRx's pharmacy map: a full-width map with your dot and the
/// pins, then a plain list: name, street, hours, and the distance on the
/// right. Walgreens rows say they connect with SmartCap.
struct PharmacyResultsScreen: View {
    @Environment(OnboardingModel.self) private var model
    let area: String
    let onChosen: () -> Void
    @State private var detail: Pharmacy?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: BrandSpace.micro) {
                    Text("Pharmacies near you")
                        .achooTypography(BrandType.sheet)
                        .accessibilityAddTraits(.isHeader)
                    Text(area == "Current location" ? "Near your current location" : "Near \(area)")
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, BrandSpace.medium)

                PharmacyMap(pharmacies: FakePharmacies.all, selected: detail, onSelect: { detail = $0 })
                    .frame(height: 240)

                VStack(spacing: 0) {
                    ForEach(FakePharmacies.all) { pharmacy in
                        PharmacyRow(pharmacy: pharmacy, isChosen: model.refillPlan.pharmacy?.id == pharmacy.id) {
                            detail = pharmacy
                        }
                        Rectangle().fill(DS.Colour.line).frame(height: 1).padding(.leading, Metrics.margin)
                    }
                }
            }
            .padding(.top, BrandSpace.tight)
            .padding(.bottom, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.card)
        .sheet(item: $detail) { pharmacy in
            PharmacyDetailSheet(pharmacy: pharmacy) {
                model.choosePharmacy(pharmacy)
                detail = nil
                Task {
                    try? await Task.sleep(for: .seconds(0.35))
                    onChosen()
                }
            }
            .fittedSheet()
        }
    }
}

struct PharmacyRow: View {
    let pharmacy: Pharmacy
    var isChosen = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.select)
            action()
        } label: {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: BrandSpace.tight) {
                        Text(pharmacy.name).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                        if pharmacy.connects { SmallTag(title: "Connects", symbol: "link") }
                        if isChosen { SmallTag(title: "Yours", symbol: "checkmark") }
                    }
                    Text(pharmacy.street).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.ink)
                    OpenText(text: pharmacy.openText)
                }
                Spacer(minLength: BrandSpace.tight)
                Text(pharmacy.distanceText).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                HL.chevronRight.view(size: 16).foregroundStyle(DS.Colour.ink)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, BrandSpace.medium)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityIdentifier("pharmacy.row.\(pharmacy.id)")
    }
}

/// "Open until 10 PM" with "Open" in purple, as GoodRx colours it.
struct OpenText: View {
    let text: String

    var body: some View {
        let rest = text.hasPrefix("Open") ? String(text.dropFirst(4)) : text
        (Text(text.hasPrefix("Open") ? "Open" : "").foregroundStyle(BrandColor.accentDeep)
            + Text(rest).foregroundStyle(DS.Colour.inkSecondary))
            .achooTypography(BrandType.metadata)
    }
}

/// The map with your location dot and a pin per pharmacy.
struct PharmacyMap: View {
    let pharmacies: [Pharmacy]
    var selected: Pharmacy?
    var isInteractive = true
    var onSelect: (Pharmacy) -> Void = { _ in }

    var body: some View {
        Map(initialPosition: .region(region), interactionModes: isInteractive ? .all : []) {
            Annotation("You", coordinate: FakePharmacies.home) {
                Circle()
                    .fill(BrandColor.accent)
                    .frame(width: 14, height: 14)
                    .overlay { Circle().stroke(.white, lineWidth: 3) }
                    .shadow(color: .black.opacity(0.2), radius: 3)
            }
            ForEach(pharmacies) { pharmacy in
                Annotation(pharmacy.name, coordinate: pharmacy.coordinate) {
                    Button { onSelect(pharmacy) } label: {
                        Image(systemName: "cross.case.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(BrandColor.onBrand)
                            .frame(width: 28, height: 28)
                            .background(selected == pharmacy ? BrandColor.accentDeep : BrandColor.accent, in: Circle())
                            .overlay { Circle().stroke(.white, lineWidth: 2) }
                    }
                    .buttonStyle(.plain)
                    .disabled(!isInteractive)
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    private var region: MKCoordinateRegion {
        let all = pharmacies.map(\.coordinate) + (pharmacies.count > 1 ? [FakePharmacies.home] : [])
        let lats = all.map(\.latitude), lons = all.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2,
            longitude: ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max(((lats.max() ?? 0) - (lats.min() ?? 0)) * 1.6, 0.006),
            longitudeDelta: max(((lons.max() ?? 0) - (lons.min() ?? 0)) * 1.6, 0.006)
        )
        return MKCoordinateRegion(center: center, span: span)
    }
}

// MARK: #10 Pharmacy details

/// Like Chime's location details: ✕, a logo, the name and a tag in the
/// middle, then address, hours that open up, and phone, and one big button.
struct PharmacyDetailSheet: View {
    let pharmacy: Pharmacy
    var buttonTitle = "This is my pharmacy"
    let onChoose: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showsHours = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                SheetCloseButton { dismiss() }
            }
            .frame(height: BrandSize.touch)

            VStack(spacing: BrandSpace.tight) {
                Image(systemName: "cross.case.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(BrandColor.accentDeep)
                    .frame(width: 60, height: 60)
                    .background(BrandColor.accentWash, in: Circle())
                    .accessibilityHidden(true)
                Text(pharmacy.name)
                    .achooTypography(BrandType.sheet)
                    .accessibilityAddTraits(.isHeader)
                if pharmacy.connects {
                    SmallTag(title: "Connects with SmartCap", symbol: "link")
                    Text("Order refills right from SmartCap.")
                        .achooTypography(BrandType.footnote)
                        .foregroundStyle(DS.Colour.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                row(symbol: "mappin.and.ellipse") {
                    Text(pharmacy.street).achooTypography(BrandType.fieldValue)
                    Text(pharmacy.city).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                    Text(pharmacy.distanceText).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.inkSecondary)
                }
                Button {
                    Haptics.play(.select)
                    withAnimation(DS.Motion.fadeQuick) { showsHours.toggle() }
                } label: {
                    row(symbol: "clock", trailing: showsHours ? "chevron.up" : "chevron.down") {
                        OpenText(text: pharmacy.openText)
                        if showsHours {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(pharmacy.hours, id: \.self) { line in
                                    Text(line).achooTypography(BrandType.metadata).foregroundStyle(DS.Colour.ink)
                                }
                            }
                            .padding(.top, BrandSpace.tight)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(showsHours ? "Hide hours" : "Show hours")
                row(symbol: "phone") {
                    Text(pharmacy.phone).achooTypography(BrandType.fieldValue)
                }
            }
            .padding(.top, BrandSpace.page)

            PrimaryButton(buttonTitle, action: onChoose)
                .accessibilityIdentifier("pharmacy.choose")
                .padding(.top, BrandSpace.page)
        }
        .foregroundStyle(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
        .padding(.bottom, BrandSpace.small)
    }

    private func row<Content: View>(symbol: String, trailing: String? = nil,
                                    @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: BrandSpace.small) {
            Image(systemName: symbol)
                .font(.system(size: 17))
                .frame(width: 24)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) { content() }
            Spacer(minLength: 0)
            if let trailing {
                Image(systemName: trailing).font(.system(size: 13, weight: .semibold)).padding(.top, 4)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, BrandSpace.small)
        .accessibilityElement(children: .combine)
    }
}

// MARK: From Home or Settings

/// The same two steps in their own stack, over Home.
struct RefillSetupFlow: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsResults = false

    var body: some View {
        NavigationStack {
            RefillMethodScreen(onSkip: nil) { area in
                model.pharmacySearchArea = area
                showsResults = true
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { model.isRefillSetupPresented = false }
                }
            }
            .navigationDestination(isPresented: $showsResults) {
                PharmacyResultsScreen(area: model.pharmacySearchArea) {
                    model.isRefillSetupPresented = false
                }
                .navigationBarBackButtonHidden(true)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { BackCircle { showsResults = false } }
                }
            }
        }
        .tint(BrandColor.ink)
    }
}
