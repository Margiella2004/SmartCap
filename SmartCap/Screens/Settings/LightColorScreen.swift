import AchooDesignSystem
import SwiftUI

/// "Edit light color" (node 200:344): Settings › Light. The cap's photo, then
/// a white panel with the colour switch, the swatches and Save.
struct LightColorScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(OnboardingModel.self) private var model

    /// The cap's light, kept on the phone for the prototype.
    @AppStorage("cap.lightColorOn") private var savedOn = false
    @AppStorage("cap.lightColor") private var savedSwatch = Swatch.blue.rawValue

    @State private var isOn = false
    @State private var swatch = Swatch.blue

    enum Swatch: String, CaseIterable, Identifiable {
        case red, green, blue, magenta, yellow, cyan, white
        var id: String { rawValue }

        var color: Color {
            switch self {
            case .red: Color(red: 1, green: 0.23, blue: 0.23)
            case .green: Color(red: 0.2, green: 0.72, blue: 0.07)
            case .blue: Color(red: 0, green: 0.45, blue: 0.96)
            case .magenta: Color(red: 0.97, green: 0.2, blue: 0.8)
            case .yellow: Color(red: 1, green: 0.93, blue: 0)
            case .cyan: Color(red: 0, green: 0.86, blue: 0.9)
            case .white: .white
            }
        }

        var name: String { rawValue.capitalized }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BackCircle { dismiss() }
                .accessibilityIdentifier("pushed.back")
                .padding(.horizontal, BrandSpace.tight)
                .frame(height: BrandSize.touch)

            Text("Edit light color")
                .achooTypography(BrandType.hero)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, BrandSpace.page)
                .padding(.top, BrandSpace.small)

            // The cap's photo is a named image slot; the artwork comes from design.
            ArtPanel(name: "art.device.cap")
                .frame(maxWidth: .infinity)
                .frame(height: 260)
                .padding(.horizontal, 64)
                .padding(.vertical, BrandSpace.page)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            panel
        }
        .foregroundStyle(DS.Colour.ink)
        .background(BrandColor.paper)
        .onAppear {
            isOn = savedOn
            swatch = Swatch(rawValue: savedSwatch) ?? .blue
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: $isOn.animation(DS.Motion.fadeQuick)) {
                Text("Color").achooTypography(BrandType.fieldValue)
            }
            .tint(BrandColor.accent)
            .padding(.horizontal, BrandSpace.medium)
            .frame(height: 62)
            .settingsCard()
            .onChange(of: isOn) { _, _ in Haptics.play(.select) }

            Text("Edit Device Color")
                .achooTypography(BrandType.section)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, BrandSpace.page)

            HStack(spacing: 0) {
                ForEach(Swatch.allCases) { option in
                    swatchButton(option)
                    if option != Swatch.allCases.last { Spacer(minLength: 0) }
                }
            }
            .padding(.top, BrandSpace.medium)

            AchooAction("Save") { save() }
                .padding(.top, BrandSpace.page)
                .accessibilityIdentifier("light.save")
        }
        .padding(.horizontal, BrandSpace.page)
        .padding(.top, BrandSpace.page)
        .padding(.bottom, BrandSpace.medium)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: BrandRadius.sheet, topTrailingRadius: BrandRadius.sheet, style: .continuous)
                .fill(BrandColor.card)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func swatchButton(_ option: Swatch) -> some View {
        let isSelected = option == swatch
        return Button {
            Haptics.play(.select)
            withAnimation(DS.Motion.fadeQuick) {
                swatch = option
                isOn = true
            }
        } label: {
            Circle()
                .fill(option.color)
                .overlay {
                    Circle().strokeBorder(DS.Colour.inkSecondary, lineWidth: 1).opacity(option == .white ? 1 : 0)
                }
                .padding(isSelected ? 3 : 0)
                .overlay {
                    Circle().strokeBorder(option.color == .white ? DS.Colour.ink : option.color, lineWidth: 2)
                        .opacity(isSelected ? 1 : 0)
                }
                .frame(width: 38, height: 38)
                .frame(width: BrandSize.touch, height: BrandSize.touch)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private func save() {
        savedOn = isOn
        savedSwatch = swatch.rawValue
        model.log.record("light_color_saved", ["on": isOn ? "yes" : "no", "color": swatch.rawValue])
        dismiss()
    }
}
