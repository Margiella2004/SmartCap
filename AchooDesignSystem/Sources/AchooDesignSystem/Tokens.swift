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

    /// SmartCap v3: a warm off-white page, white cards, one purple. Purple
    /// marks the main action, what is selected, and what needs the person.
    public enum Palette {
        public static let ink = color(0x19191A)
        public static let supporting = color(0x5C5C5C)
        public static let fieldLabel = color(0x5C5C5C)
        public static let muted = color(0x6F6F6F)
        /// The deep purple. Named for the old navy header.
        public static let navy = color(0x743DD0)
        public static let accent = color(0x9C63FF)
        /// Button edges, selected chips, text on the light purple.
        public static let accentDeep = color(0x743DD0)
        /// The current item, the notes bar.
        public static let accentSoft = color(0xD0B7FA)
        /// A whole page or panel washed with purple.
        public static let accentWash = color(0xEFE6FD)
        /// Journal bars: a good day's bar and the circle behind its face.
        public static let moodGood = color(0xE6F1FA)
        public static let moodGoodFace = color(0xCBD2F3)
        /// Journal bars: an okay or low day's bar and its face circle.
        public static let moodQuiet = color(0xF4EBFC)
        public static let moodQuietFace = color(0xDBCDE9)
        /// The logs sheet, a touch lighter than the page.
        public static let logsSheet = color(0xFCFCFB)
        public static let onBrand = color(0xFFFFFF)
        public static let onBrandSecondary = color(0xEDE3FF)

        @available(*, deprecated, renamed: "accent")
        public static let lime = accent
        public static let paper = color(0xF7F7F7)
        public static let brandBase = color(0xF7F7F7)
        public static let card = color(0xFFFFFF)
        public static let sheet = color(0xFFFFFF)
        public static let cardBorder = color(0xE8E8E8)
        public static let controlBorder = color(0xCFCFCF)
        public static let quiet = color(0xF1F1F1)
        public static let success = color(0x9C63FF)
        public static let successSurface = color(0xEFE6FD)
        public static let unvisited = color(0xE6E6E6)
        public static let track = color(0xEFEFEF)
        public static let lavender = color(0xD0B7FA)
        public static let selector = color(0xF1F1F1)
        public static let warning = color(0xFFF1DB)
        public static let warningInk = color(0x7A4A00)
        public static let prompt = color(0xFFFFFF)
        public static let closeSurface = color(0xFFFFFF)
        public static let originalCloseIcon = color(0x19191A)
        public static let disabled = color(0xE8E8E8)
        public static let disabledInk = color(0x7A7A7A)
        public static let scrim = color(0x000000).opacity(0.3)
        public static let danger = color(0xA12735)
        public static let dangerSurface = color(0xFDEEEF)
        public static let chartGreen = color(0x9C63FF)
        public static let chartLime = color(0xD0B7FA)
        public static let chartOrange = color(0x743DD0)
        public static let chartPeach = color(0xEFE6FD)
        public static let chartBlue = color(0xDCEAF7)
        public static let consultationSurface = color(0xEFE6FD)
        public static let labSurface = color(0xFFF1DB)
        public static let followUpSurface = color(0xF1F1F1)
        public static let prescriptionSurface = color(0xEFE6FD)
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

    /// Every corner is square. Circles are drawn as circles where a thing is round by nature.
    /// Rounded by role: chips 8, buttons, options and tiles 16, cards 20,
    /// sheets 38. Circles stay circles.
    public enum Radius {
        public static let bar: CGFloat = 4
        public static let tile: CGFloat = 16
        public static let smallPill: CGFloat = 8
        public static let selector: CGFloat = 12
        public static let field: CGFloat = 16
        public static let search: CGFloat = 29
        public static let summary: CGFloat = 20
        public static let card: CGFloat = 20
        public static let provider: CGFloat = 20
        public static let sheet: CGFloat = 38
        public static let navigation: CGFloat = 28
        public static let mockDevice: CGFloat = 40
        public static let button: CGFloat = 16
        public static let option: CGFloat = 16
        public static let chip: CGFloat = 8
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
        public static let card = Shadow(color: color(0x6E616B).opacity(0), radius: 0, y: 0)
        public static let action = Shadow(color: color(0x6E616B).opacity(0), radius: 0, y: 0)
        public static let floatingNavigation = Shadow(color: color(0x6E616B).opacity(0.08), radius: 26, y: -6)
        /// The one shadow: a bottom sheet's soft top edge.
        public static let sheet = Shadow(color: color(0x6E616B).opacity(0.08), radius: 26, y: -6)
        /// How far the main button's deep-purple edge shows under it.
        public static let buttonEdge: CGFloat = 5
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
        surface.base
        .clipped()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
