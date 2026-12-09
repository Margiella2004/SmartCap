import SwiftUI

typealias C = AchooTokens.Palette
typealias S = AchooTokens.Space
typealias R = AchooTokens.Radius
typealias D = AchooTokens.Size
typealias T = AchooTokens.Typography

public enum AchooIcon: String, Sendable {
    case search, location, insurance, arrow, important, open, chevron
    case consultation, lab, followUp, prescription, calendar, directions, message, coverage, parent, parentArrow

    public var image: Image { Image("achoo-" + rawValue, bundle: .module) }

    public func view(size: CGFloat) -> some View {
        image.resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
    }
}

public struct AchooCard<Content: View>: View {
    private let inset: CGFloat
    private let radius: CGFloat
    private let shadow: Bool
    private let content: Content

    public init(inset: CGFloat = AchooTokens.Space.financeInset,
                radius: CGFloat = AchooTokens.Radius.card, shadow: Bool = true,
                @ViewBuilder content: () -> Content) {
        self.inset = inset
        self.radius = radius
        self.shadow = shadow
        self.content = content()
    }

    public var body: some View {
        let outline = RoundedRectangle(cornerRadius: radius)
        let depth = AchooTokens.Depth.card
        content.padding(inset).frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card, in: outline)
            .overlay { outline.strokeBorder(C.cardBorder, lineWidth: 1).allowsHitTesting(false) }
            .shadow(color: shadow ? depth.color : .clear, radius: depth.radius, y: depth.y)
    }
}

public enum AchooActionStyle: Sendable {
    case primary, dark, outline, quiet
}

public struct AchooAction: View {
    private let title: String
    private let style: AchooActionStyle
    private let icon: AchooIcon?
    private let compact: Bool
    private let fullWidth: Bool
    private let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    public init(_ title: String, style: AchooActionStyle = .primary, icon: AchooIcon? = nil,
                compact: Bool = false, fullWidth: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.icon = icon
        self.compact = compact
        self.fullWidth = fullWidth
        self.action = action
    }

    private var fill: Color {
        guard enabled else { return C.disabled }
        return switch style {
        case .primary: C.accent
        case .dark: C.ink
        case .outline: C.card
        case .quiet: C.quiet
        }
    }

    public var body: some View {
        let depth = AchooTokens.Depth.action
        Button(action: action) {
            HStack(spacing: S.small) {
                AchooText(title, compact ? T.medium : T.action,
                          color: !enabled ? C.disabledInk : style == .dark ? C.card : C.ink)
                if let icon { icon.view(size: compact ? 16 : 20) }
            }
            .padding(.horizontal, S.medium)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(minHeight: compact ? D.compactAction : D.action)
            .background(fill, in: Capsule())
            .overlay {
                if style == .outline && enabled { Capsule().strokeBorder(C.controlBorder) }
            }
            .shadow(color: enabled && style == .primary ? depth.color : .clear, radius: depth.radius, y: depth.y)
            .frame(minHeight: D.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
    }
}

struct AchooPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.73 : 1)
    }
}

public struct AchooIconButton: View {
    private let title: String
    private let icon: AchooIcon?
    private let action: () -> Void

    public init(_ title: String, icon: AchooIcon? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Group {
                if let icon { icon.view(size: 20) }
                else { Image(systemName: "xmark").font(.system(size: 15, weight: .medium)) }
            }
            .foregroundStyle(C.ink)
            .frame(width: D.compactAction, height: D.compactAction)
            .background(C.closeSurface, in: Circle())
            .frame(width: D.touch, height: D.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(AchooPressStyle())
        .accessibilityLabel(title)
    }
}

public enum AchooBadgeTone: Sendable {
    case neutral, positive, warning, pending

    var colors: (foreground: Color, background: Color) {
        switch self {
        case .neutral: (C.ink, C.quiet)
        case .positive: (C.ink, C.successSurface)
        case .warning: (C.warningInk, C.warning)
        case .pending: (C.supporting, C.prescriptionSurface)
        }
    }
}

public struct AchooBadge: View {
    private let title: String
    private let tone: AchooBadgeTone
    private let icon: AchooIcon?

    public init(_ title: String, tone: AchooBadgeTone = .neutral, icon: AchooIcon? = nil) {
        self.title = title
        self.tone = tone
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: S.segment) {
            if let icon { icon.view(size: 17) }
            AchooText(title, T.badge, color: tone.colors.foreground)
        }
        .padding(.horizontal, S.compact)
        .padding(.vertical, S.micro)
        .frame(minHeight: 26)
        .background(tone.colors.background, in: Capsule())
        .fixedSize(horizontal: false, vertical: true)
    }
}

public struct AchooSearchField: View {
    private let prompt: String
    private let height: CGFloat
    @Binding private var query: String
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .body) private var size = 16.0

    public init(_ prompt: String, query: Binding<String>, compact: Bool = false, height: CGFloat? = nil) {
        self.prompt = prompt
        self.height = height ?? (compact ? D.touch : D.search)
        _query = query
    }

    public var body: some View {
        HStack(spacing: S.small) {
            AchooIcon.search.view(size: height == D.touch ? 18 : 22)
            TextField("", text: $query, prompt: Text(prompt).foregroundStyle(C.supporting))
                .font(Font(AchooFonts.font(T.searchLabel, scaledSize: size)))
                .foregroundStyle(C.ink)
                .submitLabel(.search)
                .focused($focused)
                .accessibilityLabel(prompt)
        }
        .padding(.horizontal, S.financeInset)
        .frame(minHeight: height)
        .background(C.card, in: RoundedRectangle(cornerRadius: R.search))
        .overlay { RoundedRectangle(cornerRadius: R.search).strokeBorder(focused ? C.ink : C.controlBorder, lineWidth: focused ? 2 : 1).allowsHitTesting(false) }
    }
}

public struct AchooField: View {
    private let title: String
    private let prompt: String
    private let error: String?
    @Binding private var value: String
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .body) private var size = 16.0

    public init(_ title: String, prompt: String = "", value: Binding<String>, error: String? = nil) {
        self.title = title
        self.prompt = prompt
        self.error = error
        _value = value
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: S.tight) {
            AchooText(title, T.body, color: C.supporting)
            TextField(prompt, text: $value)
                .font(Font(AchooFonts.font(T.searchLabel, scaledSize: size)))
                .foregroundStyle(C.ink)
                .padding(.horizontal, S.controlInset)
                .frame(minHeight: D.action)
                .background(C.card, in: RoundedRectangle(cornerRadius: R.field))
                .overlay {
                    RoundedRectangle(cornerRadius: R.field)
                        .strokeBorder(error != nil ? C.danger : focused ? C.ink : C.controlBorder, lineWidth: focused ? 2 : 1)
                        .allowsHitTesting(false)
                }
                .focused($focused)
                .accessibilityLabel(title)
            if let error { AchooText(error, T.footnote, color: C.danger) }
        }
    }
}

public struct AchooSegmentedControl<Option: Hashable>: View {
    private let options: [Option]
    private let title: (Option) -> String
    @Binding private var selection: Option

    public init(_ options: [Option], selection: Binding<Option>, title: @escaping (Option) -> String) {
        self.options = options
        self.title = title
        _selection = selection
    }

    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    AchooText(title(option), T.financeSwitch,
                              color: selection == option ? C.ink : C.supporting)
                        .padding(.horizontal, S.tight)
                        .frame(minHeight: 26)
                        .background(selection == option ? C.card : .clear, in: Capsule())
                        .frame(minHeight: D.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AchooPressStyle())
                .accessibilityAddTraits(selection == option ? .isSelected : [])
            }
        }
        .padding(.horizontal, 3)
        .background { Capsule().fill(C.selector).frame(height: 32) }
    }
}

public struct AchooProgressSteps: View {
    private let labels: [String]
    private let completed: Int
    private let showsLabels: Bool
    private let activeColor: Color

    public init(_ labels: [String], completed: Int, showsLabels: Bool = true,
                activeColor: Color = AchooTokens.Palette.success) {
        self.labels = labels
        self.completed = completed
        self.showsLabels = showsLabels
        self.activeColor = activeColor
    }

    public var body: some View {
        HStack(alignment: .bottom, spacing: S.segment) {
            ForEach(labels.indices, id: \.self) { index in
                VStack(spacing: S.segment) {
                    if showsLabels { AchooText(labels[index], T.progress, color: C.supporting).multilineTextAlignment(.center) }
                    Capsule().fill(index < completed ? activeColor : C.unvisited).frame(height: D.progress)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(min(max(0, completed), labels.count)) of \(labels.count) steps complete")
    }
}
