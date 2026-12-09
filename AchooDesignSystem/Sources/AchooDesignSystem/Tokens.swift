import SwiftUI

public enum AchooTokens {
    public static func color(_ rgb: UInt32) -> Color {
        Color(.sRGB, red: Double((rgb >> 16) & 255) / 255,
              green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    /// Names follow the source Figma variable paths.
    public static func figmaColor(_ name: String) -> Color {
        let key = name.split(whereSeparator: { !$0.isASCII || !$0.isLetter && !$0.isNumber }).joined(separator: "-")
        return Color("achoo-f-" + key, bundle: .module)
    }

    public enum Palette {
        public static let ink = figmaColor("color/ink")
        public static let supporting = figmaColor("palette/374439")
        public static let fieldLabel = figmaColor("color/text/search-field-label")
        public static let muted = figmaColor("color/muted")
        public static let navy = color(0x1F3152)
        public static let accent = color(0xFF7E1D)
        public static let onBrand = color(0xFFFDF9)
        public static let onBrandSecondary = onBrand.opacity(0.88)

        @available(*, deprecated, renamed: "accent")
        public static let lime = accent
        public static let paper = figmaColor("color/surface")
        public static let brandBase = color(0xF2EEE8)
        public static let card = figmaColor("color/card")
        public static let sheet = figmaColor("palette/fffefb")
        public static let cardBorder = figmaColor("palette/e4e7de")
        public static let controlBorder = figmaColor("color/control-line")
        public static let quiet = figmaColor("palette/f5f5ee")
        public static let success = figmaColor("color/preparation-complete")
        public static let successSurface = figmaColor("palette/e9efe2")
        public static let unvisited = figmaColor("color/progress-unvisited")
        public static let track = figmaColor("palette/eef0e8")
        public static let lavender = figmaColor("palette/a38ad7")
        public static let selector = color(0xF3F1F6)
        public static let warning = color(0xF3EDD0)
        public static let warningInk = color(0x65530F)
        public static let prompt = figmaColor("palette/eef1dc")
        public static let closeSurface = figmaColor("color/action/close-surface")
        public static let originalCloseIcon = figmaColor("color/action/close-icon")
        public static let disabled = figmaColor("palette/e4e7de")
        public static let disabledInk = color(0x545850)
        public static let scrim = color(0x203728).opacity(0.34)
        public static let danger = color(0xA12735)
        public static let dangerSurface = color(0xFDEEEF)
        public static let chartGreen = color(0x9BD631)
        public static let chartLime = color(0xDFFB94)
        public static let chartOrange = color(0xF99052)
        public static let chartPeach = color(0xFFD0A1)
        public static let chartBlue = color(0x809AD3)
        public static let consultationSurface = figmaColor("palette/f2ecfa")
        public static let labSurface = color(0xFFF1E3)
        public static let followUpSurface = color(0xE7F8F5)
        public static let prescriptionSurface = color(0xF2ECFA)
    }

    public enum Space {
        public static let micro: CGFloat = 4
        public static let segment: CGFloat = 6
        public static let tight: CGFloat = 8
        public static let compact: CGFloat = 10
        public static let small: CGFloat = 12
        public static let controlInset: CGFloat = 14
        public static let medium: CGFloat = 16
        public static let appointmentInset: CGFloat = 17
        public static let fieldGap: CGFloat = 18
        public static let financeInset: CGFloat = 19
        public static let panel: CGFloat = 20
        public static let providerInset: CGFloat = 21
        public static let sheetInset: CGFloat = 22
        public static let page: CGFloat = 24
        public static let section: CGFloat = 28
        public static let intro: CGFloat = 30
    }

    public enum Radius {
        public static let bar: CGFloat = 6
        public static let tile: CGFloat = 10
        public static let smallPill: CGFloat = 14
        public static let selector: CGFloat = 16
        public static let field: CGFloat = 18
        public static let search: CGFloat = 20
        public static let summary: CGFloat = 24
        public static let card: CGFloat = 26
        public static let provider: CGFloat = 28
        public static let sheet: CGFloat = 32
        public static let navigation: CGFloat = 34
        public static let mockDevice: CGFloat = 40
    }

    public enum Size {
        public static let referenceWidth: CGFloat = 402
        public static let referenceHeight: CGFloat = 874
        public static let referenceColumn: CGFloat = 354
        public static let reviewColumn: CGFloat = 362
        public static let sheetWidth: CGFloat = 378
        public static let touch: CGFloat = 44
        public static let compactAction: CGFloat = 40
        public static let action: CGFloat = 56
        public static let search: CGFloat = 62
        public static let searchOption: CGFloat = 70
        public static let day: CGFloat = 80.5
        public static let time: CGFloat = 48
        public static let progress: CGFloat = 6
        public static let clinician: CGFloat = 64
        public static let smallClinician: CGFloat = 32
        public static let costIcon: CGFloat = 34
        public static let estimateRing: CGFloat = 250
        public static let estimateCard: CGFloat = 358
        public static let estimateHeight: CGFloat = 335
        public static let projectionBar: CGFloat = 22
    }

    public struct Shadow: Sendable {
        public let color: Color
        public let radius: CGFloat
        public let y: CGFloat
    }

    public enum Depth {
        public static let card = Shadow(color: color(0x203728).opacity(0.016), radius: 16, y: 4)
        public static let action = Shadow(color: color(0x203728).opacity(0.04), radius: 12, y: 5)
        public static let floatingNavigation = Shadow(color: color(0x203728).opacity(0.03), radius: 24, y: 4)
    }

    public static var sourceDefinitionsURL: URL { Bundle.module.url(forResource: "FigmaDefinitions", withExtension: "json")! }
    public static var sourceTypographyURL: URL { Bundle.module.url(forResource: "FigmaTypography", withExtension: "json")! }
}

public enum AchooSurface: Sendable {
    case workflow, brand

    public var base: Color {
        switch self {
        case .workflow: AchooTokens.Palette.paper
        case .brand: AchooTokens.Palette.brandBase
        }
    }
}

public struct AchooBackdrop: View {
    public let surface: AchooSurface
    public init(_ surface: AchooSurface = .workflow) { self.surface = surface }

    public var body: some View {
        surface.base.overlay(alignment: .top) {
            if surface == .brand {
                LinearGradient(stops: AchooTokens.BrandGradient.leading, startPoint: .top, endPoint: .bottom)
                    .overlay {
                        LinearGradient(stops: AchooTokens.BrandGradient.trailing, startPoint: .top, endPoint: .bottom)
                            .mask(LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing))
                    }
                    .frame(height: AchooTokens.Size.referenceHeight)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
