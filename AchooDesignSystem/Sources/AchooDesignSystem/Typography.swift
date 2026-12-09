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
        public static let hero = AchooTypeToken(.forum, 40, 44, tracking: -0.65, relativeTo: .largeTitle)
        public static let welcome = AchooTypeToken(.forum, 36, 38.88, tracking: -0.65, relativeTo: .largeTitle)
        public static let sheet = AchooTypeToken(.forum, 36, 39.6, relativeTo: .title)
        public static let detail = AchooTypeToken(.forum, 34.4, 37.84, tracking: -0.65, relativeTo: .title)
        public static let money = AchooTypeToken(.forum, 48, 52.8, tracking: -1, relativeTo: .largeTitle)
        public static let moneySecondary = AchooTypeToken(.forum, 36, 39, tracking: -0.65, relativeTo: .title)
        public static let sectionTight = AchooTypeToken(.forum, 24, 26.5, tracking: -0.3, relativeTo: .title2)
        public static let section = AchooTypeToken(.forum, 24, 28.8, tracking: -0.3, relativeTo: .title2)
        public static let sectionRelaxed = AchooTypeToken(.forum, 24, 36, tracking: -0.3, relativeTo: .title2)
        public static let appointmentDate = AchooTypeToken(.forum, 24, 33.6, tracking: -0.3, relativeTo: .title2)
        public static let financeHeading = AchooTypeToken(.forum, 22, 32, tracking: -0.3, relativeTo: .title2)
        public static let searchLabel = AchooTypeToken(.manrope, 16, 24)
        public static let fieldValue = AchooTypeToken(.manrope, 16, 24, weight: 600)
        public static let action = AchooTypeToken(.manrope, 16, 24, weight: 500)
        public static let lead = AchooTypeToken(.manrope, 15, 22.5)
        public static let body = AchooTypeToken(.manrope, 14, 21)
        public static let reading = AchooTypeToken(.manrope, 14, 23.1)
        public static let medium = AchooTypeToken(.manrope, 14, 21, weight: 500)
        public static let strong = AchooTypeToken(.manrope, 14, 21, weight: 600)
        public static let guidance = AchooTypeToken(.manrope, 13, 20.8)
        public static let metadata = AchooTypeToken(.manrope, 13, 19.5, relativeTo: .footnote)
        public static let footnote = AchooTypeToken(.manrope, 12, 18, relativeTo: .caption)
        public static let badge = AchooTypeToken(.manrope, 12, 18, weight: 500, relativeTo: .caption)
        public static let progress = AchooTypeToken(.manrope, 11, 16.5, relativeTo: .caption)
        public static let availability = AchooTypeToken(.manrope, 9, 12, relativeTo: .caption2)
        public static let smallAction = AchooTypeToken(.manrope, 10.6875, 10.6875, relativeTo: .caption2)
        public static let financeSwitch = AchooTypeToken(.inter, 12, 18, weight: 500, tracking: -0.2, relativeTo: .caption)
        public static let threshold = AchooTypeToken(.inter, 14, 17, weight: 600)
        public static let financePhase = AchooTypeToken(.arimo, 13, 15.6, relativeTo: .footnote)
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
        let base = CTFontCreateWithFontDescriptor(descriptor, scaledSize, nil)
        guard token.family != .forum else { return base }
        let coordinates = [NSNumber(value: 0x77676874): NSNumber(value: token.weight)]
        let variations = CTFontDescriptorCreateWithAttributes(
            [kCTFontVariationAttribute as String: coordinates] as CFDictionary
        )
        return CTFontCreateCopyWithAttributes(base, scaledSize, nil, variations)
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
