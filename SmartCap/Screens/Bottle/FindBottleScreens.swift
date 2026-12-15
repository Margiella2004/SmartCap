import AchooDesignSystem
import MapKit
import SwiftUI

// Find my bottle:
// 1. a map with the bottle where the phone last had it, and a small sheet
//    with "Updated …" and Search (after Oura's "Searching for a ring");
// 2. Search opens Locate, a compass finder: an arrow that points to the
//    bottle, how far it is and which way ("20 ft to your right"), an X to
//    stop and a round button to ring it, over the breathing gradient (its
//    hot centre sits behind the arrow). Close by, a white circle: "Right here".
// Prototype: the distance and direction are acted out. A cap with Bluetooth
// alone can tell closeness but not direction; a real arrow needs
// Ultra Wideband in the cap. With `-gameLink`, the Afterlight game drives both
// instead (GameLink).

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

/// The compass finder, over the breathing gradient. Words sit on the cream
/// in ink; the arrow sits on the glow in white.
struct LocateBottleScreen: View {
    @Environment(OnboardingModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stage: FindStage = .searching
    /// Feet to the bottle and its bearing from straight ahead, in degrees
    /// (positive to the right). Acted out in the prototype.
    @State private var feet: Double = 20
    @State private var bearing: Double = 70
    @State private var walkTask: Task<Void, Never>?
    @State private var isRinging = false
    /// The opening "Searching" moment is over.
    @State private var hasSearched = false
    @State private var toast: String?
    /// The dial's middle on screen, so the glow's centre sits behind it.
    @State private var dialMidY: CGFloat?
    /// The screen's width: the far-away ring sits just inside it.
    @State private var width: CGFloat = 375

    private var game: GameLink { .shared }

    /// How close you are, 0 (20 ft or more, or not found yet) to 1 (right
    /// here). Drives the glow, the ring and how frosted the arrow is.
    private var closeness: Double {
        switch stage {
        case .searching, .outOfRange: 0
        case .finding: min(max(1 - feet / 20, 0), 1)
        case .here: 1
        }
    }

    var body: some View {
        let state = model.dose.state
        let canRing = state.isCapConnected && state.proximity != .outOfRange

        VStack(alignment: .leading, spacing: 0) {
            header

            Spacer(minLength: BrandSpace.medium)

            // An overlay, so the compass (as wide as the screen far away) never
            // pushes the layout, which would grow the ring again.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .overlay {
                    FindDial(stage: stage, bearing: bearing, feet: feet, closeness: closeness, width: width, reduceMotion: reduceMotion)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { dialMidY = $0 }
                // Sits a little below the middle of the free space, nearer the reading.
                .padding(.top, BrandSpace.page)

            Spacer(minLength: BrandSpace.medium)

            reading(state)
                .padding(.horizontal, BrandSpace.page)

            HStack {
                RoundFindButton(systemImage: "xmark", label: "Stop finding") {
                    walkTask?.cancel()
                    dismiss()
                }
                .accessibilityIdentifier("locate.close")
                Spacer()
                RoundFindButton(systemImage: "speaker.wave.2.fill", label: "Ring bottle", isOn: isRinging) {
                    ring(state)
                }
                .disabled(!canRing)
                .accessibilityIdentifier("locate.ring")
            }
            .padding(.horizontal, BrandSpace.page)
            .padding(.top, BrandSpace.section)
            .padding(.bottom, BrandSpace.small)
        }
        .foregroundStyle(DS.Colour.ink)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background {
            GeometryReader { proxy in
                AnimatedFindGlow(closeness: closeness, width: width,
                                 centerY: dialMidY ?? proxy.frame(in: .global).midY)
            }
        }
        .animation(DS.Motion.springStandard, value: stage)
        .toast($toast, duration: 2)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(1.2))
            hasSearched = true
            if game.isOn {
                follow(game.reading)
            } else {
                settle(on: model.dose.state.proximity)
            }
        }
        .onChange(of: game.reading) { _, reading in
            if hasSearched { follow(reading) }
        }
        .onChange(of: model.dose.state.proximity) { _, proximity in
            guard stage != .searching else { return }
            settle(on: proximity)
        }
        .onDisappear { walkTask?.cancel() }
    }

    // MARK: Parts

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("FINDING")
                        .tracking(0.8)
                    // Three dots ripple while it's still looking; gone once it's here.
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: stage == .here || reduceMotion)) { context in
                        FindingDots(time: context.date.timeIntervalSinceReferenceDate)
                    }
                    .opacity(stage == .here ? 0 : 1)
                    .animation(.easeOut(duration: 0.3), value: stage)
                }
                .achooTypography(BrandType.badge)
                .foregroundStyle(DS.Colour.inkSecondary)
                Text("Your bottle")
                    .achooTypography(BrandType.hero)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer()
            if PrototypeControls.isAvailable, stage == .finding, walkTask == nil, !game.isOn {
                Button("Walk to it") { walk() }
                    .achooTypography(BrandType.badge)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(.white.opacity(0.7), in: Capsule())
                    .accessibilityIdentifier("locate.walk")
            }
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.small)
    }

    /// The big two-tone reading: the figure bright, the words around it dim.
    private func reading(_ state: DoseState) -> some View {
        FindReading(stage: stage, feet: feet, bearing: bearing, updated: FindCopy.updated(state))
    }

    // MARK: Behaviour

    private func settle(on proximity: DoseState.Proximity) {
        switch proximity {
        case .outOfRange:
            walkTask?.cancel(); walkTask = nil
            stage = .outOfRange
        case .near:
            walkTask?.cancel(); walkTask = nil
            if stage != .here { Haptics.play(.success) }
            stage = .here
        case .sameHome:
            if stage != .finding, !game.isOn { feet = 20; bearing = 70 }
            stage = .finding
        }
    }

    /// Presenting with the game: shows what its character sees, or searches
    /// until the character is up.
    private func follow(_ reading: GameLink.Reading?) {
        guard let reading else {
            stage = .searching
            return
        }
        // Passing directly behind flips the sign; jump, or the arrow would spin round.
        let crossesBehind = abs(reading.bearing - bearing) > 180
        withAnimation(crossesBehind ? nil : .linear(duration: 0.12)) {
            feet = reading.feet
            bearing = reading.bearing
        }
        if stage == .searching { settle(on: model.dose.state.proximity) }
    }

    private func ring(_ state: DoseState) {
        model.dose.ringCap()
        game.ringBottle()
        TonePlayer.shared.play(state.settings.tone, volume: state.settings.volume)
        Haptics.play(.buttonPress)
        toast = "Ringing your bottle"
        isRinging = true
        Task {
            try? await Task.sleep(for: .seconds(3))
            isRinging = false
        }
    }

    /// Prototype: walks toward the bottle. The arrow swings round to ahead,
    /// the feet count down, then the bottle is "Right here".
    private func walk() {
        walkTask = Task { @MainActor in
            let startFeet = feet, startBearing = bearing
            let steps = 12
            for step in 1...steps {
                try? await Task.sleep(for: .milliseconds(500))
                if Task.isCancelled { return }
                let t = Double(step) / Double(steps)
                withAnimation(DS.Motion.springStandard) {
                    feet = max(1, startFeet * (1 - t))
                    bearing = startBearing * (1 - t) * (1 - t) + sin(t * 9) * 10 * (1 - t)
                }
                if step % 3 == 0 { Haptics.play(.select) }
            }
            model.dose.setProximity(.near)
            walkTask = nil
        }
    }
}

enum FindStage: Equatable {
    case searching, outOfRange, finding, here
}

/// The middle of the screen: dots while searching; while finding, the
/// frosted arc and dot riding the glow's ring with the arrow in the middle,
/// all fading out at 2 ft; nothing but the glow once it's within reach.
struct FindDial: View {
    let stage: FindStage
    let bearing: Double
    let feet: Double
    let closeness: Double
    let width: CGFloat
    let reduceMotion: Bool
    @State private var spin = false

    private let dotRadius: CGFloat = 98

    var body: some View {
        ZStack {
            switch stage {
            case .searching, .outOfRange:
                ZStack {
                    ForEach(0..<12, id: \.self) { i in
                        Circle()
                            .fill(.white.opacity(stage == .outOfRange ? 0.45 : 0.35 + Double(i) / 18))
                            .frame(width: 10, height: 10)
                            .offset(y: -dotRadius)
                            .rotationEffect(.degrees(Double(i) * 30))
                    }
                }
                .rotationEffect(.degrees(spin && stage == .searching ? 360 : 0))
                .animation(reduceMotion || stage != .searching ? nil : .linear(duration: 2.4).repeatForever(autoreverses: false), value: spin)
                .onAppear { spin = true }
                .transition(.opacity)
            case .finding:
                FindCompass(radius: GlowStage.at(closeness, width: width).dialRadius,
                            bearing: bearing,
                            frost: GlowStage.frost(closeness),
                            isShown: feet >= 2)
                    .transition(.opacity)
            case .here:
                EmptyView()
            }
        }
        .accessibilityHidden(true)
    }
}

/// The finder's arrow: a thick stroked shaft and chevron with round ends,
/// drawn on a 140 × 140 grid. design/find-compass.svg uses the same points.
struct FindArrow: Shape {
    static let size = CGSize(width: 140, height: 140)
    static let lineWidth: CGFloat = 26
    /// Tip, tail and the two ends of the chevron, from the centre.
    static let tip = CGPoint(x: 0, y: -50)
    static let tail = CGPoint(x: 0, y: 56)
    static let wing = CGPoint(x: 44, y: -6)

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / Self.size.width
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.midX + p.x * scale, y: rect.midY + p.y * scale)
        }
        let style = StrokeStyle(lineWidth: Self.lineWidth * scale, lineCap: .round, lineJoin: .round)
        var shaft = Path()
        shaft.move(to: point(Self.tail))
        shaft.addLine(to: point(Self.tip))
        var chevron = Path()
        chevron.move(to: point(CGPoint(x: -Self.wing.x, y: Self.wing.y)))
        chevron.addLine(to: point(Self.tip))
        chevron.addLine(to: point(Self.wing))
        // One outline, so the glass edge doesn't show where the strokes cross.
        return shaft.strokedPath(style).union(chevron.strokedPath(style))
    }
}

extension View {
    /// Glass in the finder: clear Liquid Glass on iOS 26. Before it, a clear
    /// tint with a bright edge (a blur adds nothing over the smooth glow).
    @ViewBuilder
    func findGlass<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.clear, in: shape)
        } else {
            background {
                shape.fill(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.2)],
                                          startPoint: .top, endPoint: .bottom))
            }
                .overlay {
                    shape.stroke(
                        LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0.15)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 1.2
                    )
                }
        }
    }
}

/// A round glass button for the bottom corners.
private struct RoundFindButton: View {
    let systemImage: String
    let label: String
    var isOn = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(isOn ? .white : DS.Colour.ink)
                .frame(width: 64, height: 64)
                .findGlass(Circle())
                .background(isOn ? DS.Colour.ink : .clear, in: Circle())
                .opacity(isEnabled ? 1 : 0.35)
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Copy

enum FindCopy {
    /// Which way the bottle is, split so the direction word can stand out:
    /// "to your " + "right", "straight " + "ahead", "behind" + " you".
    struct Direction: Equatable {
        let lead: String
        let word: String
        let tail: String
        var spoken: String { lead + word + tail }
    }

    static func direction(_ bearing: Double) -> Direction {
        let angle = abs(bearing)
        if angle < 20 { return Direction(lead: "straight ", word: "ahead", tail: "") }
        if angle > 150 { return Direction(lead: "", word: "behind", tail: " you") }
        return Direction(lead: "to your ", word: bearing > 0 ? "right" : "left", tail: "")
    }

    /// "Updated just now" while it's in range, else when it was last seen.
    static func updated(_ state: DoseState) -> String {
        guard state.proximity == .outOfRange else { return "Updated just now" }
        let seen = state.takenAt ?? Calendar.current.date(byAdding: .hour, value: -2, to: Date()) ?? Date()
        return "Last seen \(seen.formatted(date: .omitted, time: .shortened))"
    }
}

/// The big two-tone reading at the bottom of Find my bottle: the figure
/// bright, the words around it dim. The state gallery uses it too.
struct FindReading: View {
    let stage: FindStage
    let feet: Double
    let bearing: Double
    /// "Updated 5 min ago", for when it's out of range.
    let updated: String

    var body: some View {
        let dim = DS.Colour.ink.opacity(0.45)
        VStack(alignment: .leading, spacing: 0) {
            switch stage {
            case .searching:
                Text("Searching")
                Text("move around").foregroundStyle(dim)
            case .outOfRange:
                Text("Not in range")
                Text(updated.lowercased()).foregroundStyle(dim)
            case .finding:
                let direction = FindCopy.direction(bearing)
                Text("\(Int(feet.rounded()))") + Text(" ft").foregroundStyle(dim)
                Text(direction.lead).foregroundStyle(dim) + Text(direction.word) + Text(direction.tail).foregroundStyle(dim)
            case .here:
                Text("Right here")
                Text("within reach").foregroundStyle(dim)
            }
        }
        .achooTypography(BrandType.money)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .contentTransition(.numericText())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("locate.reading")
    }

    private var spoken: String {
        switch stage {
        case .searching: "Searching. Move around."
        case .outOfRange: "Not in range. \(updated)."
        case .finding: "\(Int(feet.rounded())) feet, \(FindCopy.direction(bearing).spoken)"
        case .here: "Right here, within reach."
        }
    }
}
