import CoreText
import SwiftUI
import UIKit

public enum AchooFontFamily: String, Sendable {
    case forum, manrope, inter, arimo

    fileprivate var file: String {
        switch self {
        case .forum: "Forum-Regular"
        case .manrope: "Manrope"
        case .inter: "Inter"
        case .arimo: "Arimo"
        }
    }
}

public struct AchooTypeToken: Sendable {
    public var family: AchooFontFamily
    public var size: CGFloat
    public var weight: Int
    public var lineHeight: CGFloat
    public var tracking: CGFloat
    public var relativeTo: Font.TextStyle

    public init(_ family: AchooFontFamily, _ size: CGFloat, _ lineHeight: CGFloat,
                weight: Int = 400, tracking: CGFloat = 0, relativeTo: Font.TextStyle = .body) {
        self.family = family
        self.size = size
        self.weight = weight
        self.lineHeight = lineHeight
        self.tracking = tracking
        self.relativeTo = relativeTo
    }
}

public extension AchooTokens {
    enum Typography {
        // Inter only. Titles are Medium with tight tracking; size, weight and
        // grey do the hierarchy.
        public static let hero = AchooTypeToken(.inter, 28, 33, weight: 500, tracking: -1, relativeTo: .largeTitle)
        public static let welcome = AchooTypeToken(.inter, 28, 33, weight: 500, tracking: -1, relativeTo: .largeTitle)
        public static let sheet = AchooTypeToken(.inter, 24, 29, weight: 500, tracking: -0.6, relativeTo: .title)
        public static let detail = AchooTypeToken(.inter, 24, 29, weight: 500, tracking: -0.6, relativeTo: .title)
        public static let money = AchooTypeToken(.inter, 40, 44, weight: 500, tracking: -1.4, relativeTo: .largeTitle)
        public static let moneySecondary = AchooTypeToken(.inter, 28, 33, weight: 500, tracking: -0.8, relativeTo: .title)
        public static let sectionTight = AchooTypeToken(.inter, 18, 24, weight: 500, tracking: -0.25, relativeTo: .title3)
        public static let section = AchooTypeToken(.inter, 18, 24, weight: 500, tracking: -0.25, relativeTo: .title3)
        public static let sectionRelaxed = AchooTypeToken(.inter, 18, 28, weight: 500, tracking: -0.25, relativeTo: .title3)
        public static let appointmentDate = AchooTypeToken(.inter, 18, 26, weight: 500, tracking: -0.25, relativeTo: .title3)
        public static let financeHeading = AchooTypeToken(.inter, 18, 26, weight: 500, tracking: -0.25, relativeTo: .title3)
        public static let searchLabel = AchooTypeToken(.inter, 16, 22, tracking: -0.15)
        public static let fieldValue = AchooTypeToken(.inter, 16, 22, weight: 500, tracking: -0.2)
        public static let action = AchooTypeToken(.inter, 15, 20, weight: 600)
        public static let lead = AchooTypeToken(.inter, 15, 22, tracking: -0.1)
        public static let body = AchooTypeToken(.inter, 15, 22, tracking: -0.1)
        public static let reading = AchooTypeToken(.inter, 15, 23, tracking: -0.1)
        public static let medium = AchooTypeToken(.inter, 14, 19, weight: 500)
        public static let strong = AchooTypeToken(.inter, 14, 19, weight: 600)
        public static let guidance = AchooTypeToken(.inter, 13, 19)
        public static let metadata = AchooTypeToken(.inter, 13, 19, relativeTo: .footnote)
        public static let footnote = AchooTypeToken(.inter, 12, 16, relativeTo: .caption)
        public static let badge = AchooTypeToken(.inter, 12, 16, weight: 500, relativeTo: .caption)
        public static let progress = AchooTypeToken(.inter, 11, 14, relativeTo: .caption)
        public static let availability = AchooTypeToken(.inter, 10, 12, relativeTo: .caption2)
        public static let smallAction = AchooTypeToken(.inter, 11, 14, weight: 500, relativeTo: .caption2)
        public static let chip = AchooTypeToken(.inter, 14, 19, tracking: -0.1)
        /// Onboarding step titles: centred, lighter and a size down from `hero`.
        public static let onboardingTitle = AchooTypeToken(.inter, 26, 31, tracking: -0.7, relativeTo: .title)
        /// Home's status line: "Next 8:10", "Taken today at 8:15 AM".
        public static let homeHeadline = AchooTypeToken(.inter, 26, 31, weight: 500, tracking: -0.7, relativeTo: .title)
        /// Home's tablets left, under the status.
        public static let homeCount = AchooTypeToken(.inter, 24, 29, tracking: -0.6, relativeTo: .title2)
        /// A step in a routine timeline: "Wake up Bedroom".
        public static let routineTitle = AchooTypeToken(.inter, 18, 22, weight: 500, tracking: -0.25)
        /// The line under an onboarding title.
        public static let onboardingMessage = AchooTypeToken(.inter, 15, 21, tracking: -0.1)
        public static let financeSwitch = AchooTypeToken(.inter, 12, 18, relativeTo: .caption)
        public static let threshold = AchooTypeToken(.inter, 14, 17, weight: 500)
        public static let financePhase = AchooTypeToken(.inter, 13, 16, relativeTo: .footnote)
    }
}

@MainActor
enum AchooFonts {
    private static let families: [AchooFontFamily: CTFontDescriptor] = {
        var result: [AchooFontFamily: CTFontDescriptor] = [:]
        for family in [AchooFontFamily.forum, .manrope, .inter, .arimo] {
            guard let url = Bundle.module.url(forResource: family.file, withExtension: "ttf"),
                  let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
                  let descriptor = descriptors.first
            else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            result[family] = descriptor
        }
        return result
    }()

    static func font(_ token: AchooTypeToken, scaledSize: CGFloat) -> CTFont {
        guard let descriptor = families[token.family] else {
            assertionFailure("Missing bundled font: " + token.family.rawValue)
            return CTFontCreateWithName("Helvetica" as CFString, scaledSize, nil)
        }
        guard token.family != .forum else { return CTFontCreateWithFontDescriptor(descriptor, scaledSize, nil) }
        // Set the weight on the descriptor: the file's first named instance is
        // its thinnest, and copying a font with new attributes keeps that one.
        let weighted = CTFontDescriptorCreateCopyWithVariation(
            descriptor, NSNumber(value: 0x77676874), CGFloat(token.weight)
        )
        return CTFontCreateWithFontDescriptor(weighted, scaledSize, nil)
    }
}

public struct AchooText: View {
    private let value: String
    private let token: AchooTypeToken
    private let color: Color
    @ScaledMetric private var size: CGFloat

    public init(_ value: String, _ token: AchooTypeToken = AchooTokens.Typography.body,
                color: Color = AchooTokens.Palette.ink) {
        self.value = value
        self.token = token
        self.color = color
        _size = ScaledMetric(wrappedValue: token.size, relativeTo: token.relativeTo)
    }

    public var body: some View {
        let face = AchooFonts.font(token, scaledSize: size)
        let scale = size / token.size
        let line = token.lineHeight * scale
        let naturalLine = CTFontGetAscent(face) + CTFontGetDescent(face) + CTFontGetLeading(face)
        Text(verbatim: value)
            .font(Font(face))
            .tracking(token.tracking * scale)
            .foregroundStyle(color)
            .lineSpacing(max(0, line - naturalLine))
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: line)
    }
}

public extension AchooTypeToken {
    /// The bundled face at its reference point size. Use `achooTypography`
    /// for a View that also needs Dynamic Type, tracking and line spacing.
    @MainActor var font: Font { Font(AchooFonts.font(self, scaledSize: size)) }
}

private struct AchooTypographyModifier: ViewModifier {
    let token: AchooTypeToken
    @ScaledMetric private var size: CGFloat

    init(token: AchooTypeToken) {
        self.token = token
        _size = ScaledMetric(wrappedValue: token.size, relativeTo: token.relativeTo)
    }

    func body(content: Content) -> some View {
        let face = AchooFonts.font(token, scaledSize: size)
        let scale = size / token.size
        let naturalLine = CTFontGetAscent(face) + CTFontGetDescent(face) + CTFontGetLeading(face)
        content.font(Font(face))
            .tracking(token.tracking * scale)
            .lineSpacing(max(0, token.lineHeight * scale - naturalLine))
    }
}

public extension View {
    func achooTypography(_ token: AchooTypeToken) -> some View {
        modifier(AchooTypographyModifier(token: token))
    }
}
