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

/// The app's four places, as line icons with no labels.
enum MainTab: String, CaseIterable, Identifiable {
    case today, journal, settings

    var id: String { rawValue }

    /// The tabs in the bar.
    static let shown: [MainTab] = [.today, .journal, .settings]

    var title: String {
        switch self {
        case .today: "Today"
        case .journal: "Journal"
        case .settings: "Settings"
        }
    }

    var icon: HL {
        switch self {
        case .today: .today
        case .journal: .journal
        case .settings: .user
        }
    }
}

/// The signed-in app: Today, Journal and Settings behind an icon tab bar.
struct MainTabScreen: View {
    @Environment(OnboardingModel.self) private var model
    @State private var tab: MainTab = .today

    var body: some View {
        Group {
            switch tab {
            case .today: HomeScreen(onOpenTab: { tab = $0 })
            case .journal: JournalScreen()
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

