import AchooDesignSystem
import SwiftUI

/// One square on Home's grid: a label and its value top-left, a "···" menu
/// top-right and a line icon bottom-left. It fills with the accent only when
/// it needs the person.
struct HomeTile<MenuItems: View>: View {
    let label: String
    let value: String
    let icon: HL
    var needsYou = false
    /// Greys the value: missed, not connected, nothing yet.
    var isQuiet = false
    var identifier: String?
    let action: () -> Void
    @ViewBuilder var menu: MenuItems

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: {
                Haptics.play(.buttonPress)
                action()
            }) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(needsYou ? BrandColor.onBrand : BrandColor.muted)
                    Text(value)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(needsYou ? BrandColor.onBrand : isQuiet ? BrandColor.muted : BrandColor.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.opacity)
                    Spacer(minLength: BrandSpace.tight)
                    icon.view(size: 30)
                        .foregroundStyle(needsYou ? BrandColor.onBrand : BrandColor.ink)
                }
                .multilineTextAlignment(.leading)
                .padding(BrandSpace.medium)
                .padding(.trailing, BrandSpace.page)
                .frame(maxWidth: .infinity, minHeight: 180, maxHeight: .infinity, alignment: .topLeading)
                .background(needsYou ? BrandColor.accent : BrandColor.card,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(needsYou ? BrandColor.accentDeep : BrandColor.cardBorder)
                }
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(TilePressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label), \(value)")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(identifier ?? "home.tile.\(label.lowercased())")

            Menu {
                menu
            } label: {
                HL.more.view(size: 20)
                    .foregroundStyle(needsYou ? BrandColor.onBrand : BrandColor.ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(label) options")
        }
        .animation(DS.Motion.fadeQuick, value: needsYou)
        .animation(DS.Motion.fadeQuick, value: value)
    }
}

/// A Home tile in the style of a car app's controls: the name and its state
/// top-left, a "···" menu top-right, and one big round button bottom-right
/// for the tile's main action. Tapping anywhere else opens its screen. It
/// fills with the accent only when it needs the person.
struct ControlTile<MenuItems: View>: View {
    let label: String
    let value: String
    var detail: String?
    let glyph: TileGlyph
    /// What the round button does, for VoiceOver: "Order your refill".
    let roundLabel: String
    var needsYou = false
    /// Greys the value: nothing yet, unavailable.
    var isQuiet = false
    var identifier: String
    let action: () -> Void
    let roundAction: () -> Void
    @ViewBuilder var menu: MenuItems

    private var ink: Color { needsYou ? BrandColor.onBrand : DS.Colour.ink }
    private var secondary: Color { needsYou ? BrandColor.onBrandSecondary : isQuiet ? BrandColor.muted : DS.Colour.inkSecondary }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button {
                Haptics.play(.buttonPress)
                action()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .achooTypography(BrandType.section)
                        .foregroundStyle(ink)
                    Text(value)
                        .achooTypography(BrandType.metadata)
                        .foregroundStyle(secondary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.opacity)
                    if let detail {
                        Text(detail)
                            .achooTypography(BrandType.metadata)
                            .foregroundStyle(secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 64)
                }
                .multilineTextAlignment(.leading)
                .padding(BrandSpace.medium)
                .padding(.trailing, BrandSpace.page)
                .frame(maxWidth: .infinity, minHeight: 180, maxHeight: .infinity, alignment: .topLeading)
                .background(needsYou ? BrandColor.accent : BrandColor.card,
                            in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                        .strokeBorder(needsYou ? BrandColor.accentDeep : BrandColor.cardBorder)
                }
                .contentShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            }
            .buttonStyle(TilePressStyle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([label, value, detail].compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(identifier)

            Menu {
                menu
            } label: {
                HL.more.view(size: 20)
                    .foregroundStyle(ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .padding(.top, 2)
            .padding(.trailing, 2)
            .accessibilityLabel("\(label) options")
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                Haptics.play(.buttonPress)
                roundAction()
            } label: {
                glyph.view(size: 26)
                    .foregroundStyle(needsYou ? BrandColor.accentDeep : isQuiet ? BrandColor.muted : BrandColor.accentDeep)
                    .frame(width: 60, height: 60)
                    .background(needsYou ? BrandColor.onBrand : BrandColor.accentWash, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .padding(BrandSpace.small)
            .accessibilityLabel(roundLabel)
            .accessibilityIdentifier(identifier + ".round")
        }
        .animation(DS.Motion.fadeQuick, value: needsYou)
        .animation(DS.Motion.fadeQuick, value: value)
    }
}

private struct TilePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// The top of Home: the dose in big figures, the tablets left as a bar, the
/// medication's name in small grey type, and the bottle's image slot with a
/// small battery tag.
/// Pills left as a row of segments, one per pill (grouped when the bottle
/// holds more than 30). Used on Home and, full width, on the Supply screen.
/// Purple for what is left; the deeper purple once it is running low.
struct SupplyBar: View {
    let pillsLeft: Int
    let capacity: Int
    var gap: CGFloat = 2

    private var isLow: Bool { pillsLeft <= RefillCopy.orderNowDays }
    private var segments: Int { min(max(capacity, 1), 30) }
    private var filled: Int {
        let perSegment = Double(max(capacity, 1)) / Double(segments)
        return min(Int((Double(max(pillsLeft, 0)) / perSegment).rounded(.up)), segments)
    }

    var body: some View {
        HStack(spacing: gap) {
            ForEach(0..<segments, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(index < filled ? (isLow ? BrandColor.accentDeep : BrandColor.accent) : BrandColor.unvisited)
            }
        }
        .animation(DS.Motion.springSnappy, value: filled)
        .accessibilityElement()
        .accessibilityLabel(isLow ? "Running low" : "Pills left")
        .accessibilityValue("\(pillsLeft) of \(capacity)")
    }
}

struct HomeStatusBlock: View {
    let headline: String
    let pillsLeft: Int
    /// A full bottle, for the bar.
    var capacity = 30
    let medicationName: String
    let detail: String?
    /// `nil` when there is no cap.
    let battery: Int?
    let isConnected: Bool
    var isQuiet = false
    /// Taken today: the headline turns purple with a check.
    var isTaken = false
    /// The battery tag opens the bottle's control screen.
    var onBattery: (() -> Void)?
    /// The bottle's picture opens today's dose.
    var onBottle: (() -> Void)?
    /// Today, shown above the headline: "Today, Dec 12th".
    var today = Date()

    private var isLow: Bool { pillsLeft <= 7 }

    var body: some View {
        VStack(spacing: 0) {
            Text("Today, " + DoseFormat.monthDay(today))
                .achooTypography(BrandType.homeHeadline)
                .foregroundStyle(BrandColor.accent.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(alignment: .center, spacing: 8) {
                if isTaken {
                    HL.check.view(size: 15)
                        .foregroundStyle(BrandColor.onBrand)
                        .frame(width: 25, height: 25)
                        .background(BrandColor.accent, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
                Text(headline)
                    .achooTypography(BrandType.homeHeadline)
                    .foregroundStyle(isTaken ? BrandColor.accent : isQuiet ? BrandColor.muted : BrandColor.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.opacity)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity)

            Text("\(pillsLeft) left")
                .achooTypography(BrandType.homeCount)
                .foregroundStyle(BrandColor.muted)
                .contentTransition(.numericText(countsDown: true))
                .padding(.top, 4)

            tabletBar
                .padding(.top, 10)

            Button {
                Haptics.play(.buttonPress)
                onBottle?()
            } label: {
                ArtPanel(name: "art.home.bottle")
                    .frame(width: 257, height: 209)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(onBottle == nil)
            .accessibilityLabel(medicationName)
            .accessibilityHint("Opens today's dose")
            .accessibilityIdentifier("dose.card")
            .overlay(alignment: .topTrailing) {
                batteryTag.offset(x: -38, y: 4)
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .animation(DS.Motion.springStandard, value: isTaken)
        .accessibilityElement(children: .contain)
    }

    private var tabletBar: some View {
        SupplyBar(pillsLeft: pillsLeft, capacity: capacity)
            .frame(width: 150, height: 22)
    }

    @ViewBuilder
    private var batteryTag: some View {
        if let battery {
            let low = isConnected && battery < 20
            HStack(spacing: 4) {
                (isConnected ? batterySymbol(battery) : HL.battery).view(size: 14)
                Text(!isConnected ? "Not connected" : low ? "Charge soon" : "\(battery)%")
                    .achooTypography(BrandType.progress)
            }
            .foregroundStyle(BrandColor.ink)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(low ? BrandColor.accentSoft : BrandColor.card, in: Capsule())
            .overlay { Capsule().strokeBorder(low ? Color.clear : BrandColor.cardBorder) }
            .frame(minHeight: BrandSize.touch, alignment: .top)
            .contentShape(Rectangle())
            .onTapGesture { onBattery?() }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Opens your bottle's controls")
            .accessibilityLabel(!isConnected ? "Bottle not connected" : "Bottle battery \(battery) percent")
        }
    }

    private func batterySymbol(_ percent: Int) -> HL {
        switch percent {
        case ..<20: .batteryLow
        case ..<70: .batteryMedium
        default: .batteryFull
        }
    }
}

/// The app's four places, as line icons with no labels.
enum MainTab: String, CaseIterable, Identifiable {
    case today, journal, help, settings

    var id: String { rawValue }

    /// The tabs in the bar. Help opens from Home instead.
    static let shown: [MainTab] = [.today, .journal, .settings]

    var title: String {
        switch self {
        case .today: "Today"
        case .journal: "Journal"
        case .help: "Help"
        case .settings: "Settings"
        }
    }

    var icon: HL {
        switch self {
        case .today: .today
        case .journal: .journal
        case .help: .help
        case .settings: .user
        }
    }
}

struct MainTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.shown) { tab in
                Button {
                    Haptics.play(.buttonPress)
                    selection = tab
                } label: {
                    tab.icon.view(size: 24)
                        .foregroundStyle(selection == tab ? BrandColor.accent : BrandColor.ink)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, BrandSpace.tight)
        .background(BrandColor.paper)
        .overlay(alignment: .top) { Rectangle().fill(BrandColor.cardBorder).frame(height: 1) }
    }
}

/// The signed-in app: Today, Journal, Help and Settings behind an icon tab bar.
struct MainTabScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var tab: MainTab = .today

    var body: some View {
        Group {
            switch tab {
            case .today: HomeScreen(onOpenTab: { tab = $0 })
            case .journal: JournalScreen()
            case .help: HelpTabScreen()
            case .settings: SettingsHomeScreen(onOpenTab: { tab = $0 })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BrandColor.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) { MainTabBar(selection: $tab) }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: tab, initial: true) { _, tab in TapRecorder.shared.homeTab = tab.rawValue }
        .onChange(of: model.isDoseFocusRequested) { _, requested in
            if requested { tab = .today }
        }
        .onChange(of: model.appMapTarget, initial: true) { _, target in
            guard let target else { return }
            tab = target.tab
            if target == .journal { model.appMapTarget = nil }
        }
        .onChange(of: model.isCheckInRequested) { _, requested in
            if requested { tab = .today }
        }
        // Refill and missed-dose sheets slide up over a dimmed screen.
        .sheet(item: Binding(get: { model.refillSheet }, set: { model.refillSheet = $0 })) { sheet in
            RefillSheetView(sheet: sheet).environment(model)
        }
        .sheet(item: Binding(get: { model.contactSheet }, set: { value in
            // The Level 2 warning can't be swiped away: only its buttons close it.
            if value == nil, model.contactSheet == .warning { return }
            model.contactSheet = value
        })) { sheet in
            ContactSheetView(sheet: sheet).environment(model)
        }
        .fullScreenCover(isPresented: Binding(get: { model.isContactSetupPresented }, set: { model.isContactSetupPresented = $0 })) {
            ContactSetupFlow().environment(model)
        }
        .fullScreenCover(isPresented: Binding(get: { model.isRefillSetupPresented }, set: { model.isRefillSetupPresented = $0 })) {
            RefillSetupFlow().environment(model)
        }
        .onChange(of: model.refillSheet) { _, sheet in
            if sheet != nil { tab = .today }
        }
        .onChange(of: model.contactSheet) { _, sheet in
            if sheet != nil { tab = .today }
        }
    }
}

/// "Need help now?" as its own tab: the crisis lines and the people you trust.
/// Test mode decides whether a call or text is really placed.
struct HelpTabScreen: View {
    var body: some View {
        SupportScreen(tier: .needsHelpNow, entry: nil, checkedInFrom: "help_tab", onDone: {}, onHelp: {}, showsDone: false)
            .background(BrandColor.paper)
    }
}

