import AchooDesignSystem
import MapKit
import SwiftUI

// Find my bottle, after Oura's "Searching for a ring" flow:
// 1. a map with the bottle where the phone last had it, and a small sheet
//    with "Updated …" and Search;
// 2. Search opens Locate: one big word that warms up as you walk
//    ("Nearby", then "Right here"), with Ring and its volume.
// The cap has Bluetooth only, so the map is street-level and Locate shows
// closeness, not direction.

// MARK: - Map

struct FindBottleScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showsLocate = false

    var body: some View {
        let state = model.dose.state

        Map(initialPosition: .region(MKCoordinateRegion(
            center: FakePharmacies.home,
            span: MKCoordinateSpan(latitudeDelta: 0.006, longitudeDelta: 0.006)
        ))) {
            Annotation("Your bottle", coordinate: FakePharmacies.home) {
                BottlePin(isDimmed: state.proximity == .outOfRange)
            }
            .annotationTitles(.hidden)
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .top) {
            ZStack {
                Text("Find my bottle")
                    .achooTypography(BrandType.medium)
                    .padding(.horizontal, BrandSpace.small)
                    .padding(.vertical, BrandSpace.micro)
                    .background(.white.opacity(0.9), in: Capsule())
                HStack {
                    BackCircle { dismiss() }
                        .accessibilityIdentifier("pushed.back")
                    Spacer()
                }
            }
            .padding(.horizontal, BrandSpace.tight)
            .frame(height: BrandSize.touch)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { sheet(state) }
        .foregroundStyle(DS.Colour.ink)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $showsLocate) { LocateBottleScreen() }
    }

    /// Oura's card: picture, name, where, "Updated …", and Search.
    private func sheet(_ state: DoseState) -> some View {
        HStack(alignment: .center, spacing: BrandSpace.small) {
            ArtSlot(name: "art.find.thumb", size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("Your bottle")
                    .achooTypography(BrandType.fieldValue)
                Text(state.proximity == .outOfRange ? "Home" : "Home · \(state.spotName)")
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                Text(FindCopy.updated(state))
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
            }
            Spacer(minLength: 0)
            Button {
                Haptics.play(.select)
                showsLocate = true
            } label: {
                Text("Search")
                    .achooTypography(BrandType.medium)
                    .foregroundStyle(DS.Colour.ink)
                    .padding(.horizontal, BrandSpace.medium)
                    .frame(height: 40)
                    .background(BrandColor.quiet, in: Capsule())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("find.search")
        }
        .padding(.horizontal, BrandSpace.panel)
        .padding(.top, BrandSpace.panel)
        .padding(.bottom, BrandSpace.small)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: BrandRadius.sheet, topTrailingRadius: BrandRadius.sheet, style: .continuous)
                .fill(BrandColor.sheet)
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: .black.opacity(0.08), radius: 12, y: -2)
        }
        .overlay(alignment: .top) {
            Capsule().fill(DS.Colour.line).frame(width: 36, height: 5).padding(.top, BrandSpace.tight)
        }
    }
}

/// The bottle on the map: its picture slot in a soft purple circle.
private struct BottlePin: View {
    let isDimmed: Bool

    var body: some View {
        ZStack {
            Circle().fill(BrandColor.accent.opacity(0.18)).frame(width: 96, height: 96)
            Circle().fill(.white).frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.15), radius: 4, y: 1)
            ArtSlot(name: "art.find.pin", size: 36)
                .clipShape(Circle())
        }
        .opacity(isDimmed ? 0.5 : 1)
        .accessibilityLabel("Your bottle")
    }
}

// MARK: - Locate

/// Oura's Locate screen: the big graphic, "Your bottle", one big word for how
/// close you are, and one line. Ring and its volume sit at the bottom.
struct LocateBottleScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var isSearching = true
    @State private var toast: String?

    var body: some View {
        let state = model.dose.state
        let reading = isSearching ? FindCopy.Reading.searching : FindCopy.reading(state.proximity)
        let canRing = state.isCapConnected && state.proximity != .outOfRange

        VStack(spacing: 0) {
            PushedTopBar(title: "Locate")

            ArtPanel(name: "art.find.locate")
                .frame(width: 260, height: 260)
                .padding(.top, BrandSpace.page)

            VStack(spacing: BrandSpace.tight) {
                Text("Your bottle")
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
                Text(reading.title)
                    .achooTypography(BrandType.money)
                    .foregroundStyle(reading == .rightHere ? BrandColor.accent : DS.Colour.ink)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("locate.reading")
                Text(reading.line(state))
                    .achooTypography(BrandType.body)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, BrandSpace.page)
            .padding(.horizontal, BrandSpace.page)
            .animation(DS.Motion.fadeQuick, value: reading)

            Spacer(minLength: BrandSpace.medium)

            VStack(spacing: BrandSpace.medium) {
                StopSlider(
                    labels: CapSettings.volumeLabels,
                    systemImage: "speaker.wave.2.fill",
                    selection: Binding(
                        get: { state.settings.volume },
                        set: { level in model.dose.updateSettings { $0.volume = level } }
                    )
                )
                .accessibilityIdentifier("locate.volume")
                AchooAction("Ring bottle") {
                    model.dose.ringCap()
                    TonePlayer.shared.play(state.settings.tone, volume: state.settings.volume)
                    toast = "Ringing your bottle"
                }
                .disabled(!canRing)
                .accessibilityIdentifier("locate.ring")
                if PrototypeControls.isAvailable, state.proximity != .near, !isSearching {
                    LinkButton("Prototype: walk to it") { model.dose.walkToBottle() }
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, BrandSpace.small)
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .toast($toast, duration: 2)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(1.2))
            withAnimation(DS.Motion.fadeQuick) { isSearching = false }
        }
    }
}

// MARK: - Copy

enum FindCopy {
    enum Reading: Equatable {
        case searching, notInRange, nearby, rightHere

        var title: String {
            switch self {
            case .searching: "Searching"
            case .notInRange: "Not in range"
            case .nearby: "Nearby"
            case .rightHere: "Right here"
            }
        }

        func line(_ state: DoseState) -> String {
            switch self {
            case .searching: "Hold your phone still."
            case .notInRange: FindCopy.updated(state) + "."
            case .nearby: "Check behind or inside things."
            case .rightHere: "It's within reach."
            }
        }
    }

    static func reading(_ proximity: DoseState.Proximity) -> Reading {
        switch proximity {
        case .near: .rightHere
        case .sameHome: .nearby
        case .outOfRange: .notInRange
        }
    }

    /// "Updated just now" while it's in range, else when it was last seen.
    static func updated(_ state: DoseState) -> String {
        guard state.proximity == .outOfRange else { return "Updated just now" }
        let seen = state.takenAt ?? Calendar.current.date(byAdding: .hour, value: -2, to: Date()) ?? Date()
        return "Last seen \(seen.formatted(date: .omitted, time: .shortened))"
    }
}
