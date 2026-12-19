import AchooDesignSystem
import SwiftUI
import UIKit

extension ArtName {
    /// The welcome screen's picture: a placeholder until the user supplies
    /// one. (The old cap photo is still in the catalog as "art.welcome.cap".)
    static let welcome = "art.welcome"
    // The cap sync, after Oura's ring pairing. Placeholders until the user
    // supplies the pictures.
    static let capConnect = "art.cap.sync.connect"
    static let capCard = "art.cap.sync.row"
    static let capYours = "art.cap.sync.yourCap"
    static let capPaired = "art.cap.sync.connected"
    static let capTrouble = "art.cap.sync.trouble"
    static let capBluetooth = "art.cap.sync.bluetooth"
    static let capScrew = "art.cap.screw"
    static let capNotTight = "art.cap.notTight"
    static let capNoFit = "art.cap.noFit"
    static let capEmpty = "art.cap.empty"
    static let capLostConnection = "art.cap.lostConnection"
    static let capOpen = "art.cap.open"
    static let capWaiting = "art.cap.waiting"
}

/// The "Add your cap" frame: a bar with a centred title, a close button, and a
/// back chevron where a step has somewhere to go back to. The bar matches the
/// screen: light on the light steps, dark on the dark ones.
struct CapFrame<Content: View>: View {
    @Environment(OnboardingModel.self) private var model

    var title = "Add your cap"
    var isDark: Bool
    var onBack: (() -> Void)?
    /// A quiet "Skip" in place of the close button.
    var onSkip: (() -> Void)?
    @ViewBuilder var content: Content

    @State private var isClosing = false

    var body: some View {
        VStack(spacing: 0) {
            bar
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isDark ? BrandColor.ink : BrandColor.paper)
                .inverted(isDark)
        }
        .background((isDark ? BrandColor.ink : BrandColor.paper).ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
        .alert("Stop setting up your cap?", isPresented: $isClosing) {
            Button("Keep going", role: .cancel) {}
            Button("Set up later") { model.setUpCapLater() }
        }
    }

    /// During onboarding the setup progress line takes the title's place.
    /// Opened later from Home, the cap steps keep their title.
    private var setupProgress: [SetupBar]? {
        model.path.contains(.home) ? nil : model.setupBars
    }

    private var bar: some View {
        ZStack {
            if setupProgress == nil {
                Text(title)
                    .achooTypography(BrandType.body)
                    .foregroundStyle(barInk)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(spacing: BrandSpace.tight) {
                if let onBack {
                    barButton("chevron.left", label: "Back", action: onBack)
                } else if setupProgress != nil {
                    Color.clear.frame(width: BrandSize.touch, height: BrandSize.touch)
                }
                if let setupProgress {
                    ProgressLine(bars: setupProgress, isDark: isDark)
                        .frame(maxWidth: .infinity)
                } else {
                    Spacer()
                }
                if let onSkip {
                    Button("Skip", action: onSkip)
                        .achooTypography(BrandType.action)
                        .foregroundStyle(barInk)
                        .frame(minWidth: BrandSize.touch, minHeight: BrandSize.touch)
                } else {
                    barButton("xmark", label: "Close") { isClosing = true }
                }
            }
        }
        .padding(.horizontal, BrandSpace.small)
        .frame(height: 52)
        .background(isDark ? BrandColor.ink : BrandColor.paper)
    }

    private var barInk: Color { isDark ? DS.Colour.inverse : DS.Colour.ink }

    private func barButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(barInk)
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// A light step: the illustration in the top half, then a centred title and
/// line, and the actions pinned to the bottom.
struct CapLightStep<Overlay: View, Extra: View, Actions: View>: View {
    let art: String
    let title: String
    let line: String
    /// The illustration fades back while the cap is being checked.
    var isFaded = false
    @ViewBuilder var overlay: Overlay
    @ViewBuilder var extra: Extra
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                BrandColor.quiet
                ArtPanel(name: art).opacity(isFaded ? 0.25 : 1)
                overlay
            }
            .containerRelativeFrame(.vertical) { length, _ in length * 0.5 }
            .animation(DS.Motion.fadeIn, value: isFaded)

            ScrollView {
                VStack(spacing: BrandSpace.small) {
                    AchooText(title, BrandType.hero, color: DS.Colour.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                    Text(line)
                        .secondaryStyle()
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    extra
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Metrics.margin)
                .padding(.top, BrandSpace.page)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 4) { actions }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, 8)
        }
    }
}

/// A dark step: a title and a line on the left, content, actions at the bottom.
struct CapDarkStep<Content: View, Actions: View>: View {
    var art: String?
    let title: String
    var line: String?
    @ViewBuilder var content: Content
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: BrandSpace.small) {
                    if let art {
                        ArtPanel(name: art, onDark: true).frame(height: 220)
                    }
                    AchooText(title, BrandType.hero, color: DS.Colour.inverse)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let line {
                        Text(line)
                            .achooTypography(BrandType.lead)
                            .foregroundStyle(DS.Colour.inverse.opacity(0.7))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content.padding(.top, BrandSpace.small)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Metrics.margin)
                .padding(.top, BrandSpace.page)
            }
            .scrollBounceBehavior(.basedOnSize)

            VStack(spacing: 4) { actions }
                .padding(.horizontal, Metrics.margin)
                .padding(.bottom, 8)
        }
        .foregroundStyle(DS.Colour.inverse)
    }
}

