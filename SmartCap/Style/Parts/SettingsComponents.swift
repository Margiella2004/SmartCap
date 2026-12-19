import AchooDesignSystem
import SwiftUI

// SmartCap design-system parts, moved out of the screen files on 2026-12-17
// so the sketch lab and the screens share one copy.

// From Screens/Settings/SettingsRows.swift
/// A 64pt row: a title, its current value under it, and a chevron.
struct SettingsRow: View {
    let title: String
    var value: String?
    var showsChevron = true
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BrandSpace.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .achooTypography(BrandType.fieldValue)
                        .foregroundStyle(isEnabled ? DS.Colour.ink : DS.Colour.inkTertiary)
                    if let value {
                        Text(value)
                            .achooTypography(BrandType.lead)
                            .foregroundStyle(isEnabled ? DS.Colour.inkSecondary : DS.Colour.inkTertiary)
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if showsChevron {
                    HL.chevronRight.view(size: 16)
                        .foregroundStyle(DS.Colour.inkTertiary)
                }
            }
            .padding(.vertical, BrandSpace.tight)
            .frame(maxWidth: .infinity, minHeight: value == nil ? DS.Space.rowHeightCompact : DS.Space.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .disabled(!isEnabled)
        .accessibilityElement(children: .combine)
    }
}

// From Screens/Settings/SettingsRows.swift
/// A 72pt row: a title, one line of explanation, and a toggle.
struct ToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).achooTypography(BrandType.fieldValue).foregroundStyle(DS.Colour.ink)
                Text(detail)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(DS.Colour.ink)
        .padding(.horizontal, BrandSpace.panel)
        .padding(.vertical, BrandSpace.small)
        .frame(minHeight: 72)
    }
}

// From Screens/Settings/SettingsRows.swift
struct CheckmarkRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.play(.buttonPress)
            action()
        } label: {
            HStack {
                Text(title).achooTypography(BrandType.fieldValue)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(DS.Colour.ink)
            .padding(.horizontal, BrandSpace.panel)
            .frame(maxWidth: .infinity, minHeight: DS.Space.rowHeightCompact)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// From Screens/Settings/StopSlider.swift
/// A three-stop slider: a tall capsule track, a round knob that follows the
/// finger and snaps to the nearest stop, and a label under each stop.
struct StopSlider: View {
    let labels: [String]
    let systemImage: String
    @Binding var selection: Int
    /// The knob's position while it is dragged, 0...1.
    var onDrag: (Double) -> Void = { _ in }
    /// The stop the knob has just snapped to.
    var onSnap: (Int) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragFraction: Double?
    @State private var lastStop: Int?

    private let knob: CGFloat = 56
    private var stops: Int { max(labels.count, 2) }

    private var fraction: Double {
        dragFraction ?? Double(selection) / Double(stops - 1)
    }

    var body: some View {
        VStack(spacing: BrandSpace.tight) {
            GeometryReader { proxy in
                let travel = max(proxy.size.width - knob, 1)
                ZStack(alignment: .leading) {
                    Rectangle().fill(DS.Colour.line)
                    Rectangle().fill(DS.Colour.ink)
                        .frame(width: knob / 2 + travel * fraction + knob / 2)
                    Image(systemName: systemImage)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(DS.Colour.inverse)
                        .frame(width: knob, height: knob)
                        .background(DS.Colour.ink, in: Circle())
                        .overlay { Circle().strokeBorder(DS.Colour.inverse, lineWidth: 3) }
                        .offset(x: travel * fraction)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let next = min(max((value.location.x - knob / 2) / travel, 0), 1)
                            dragFraction = next
                            onDrag(next)
                            let stop = Int((next * Double(stops - 1)).rounded())
                            if stop != lastStop {
                                if lastStop != nil { Haptics.play(.sliderStop) }
                                lastStop = stop
                            }
                        }
                        .onEnded { _ in
                            let stop = Int(((dragFraction ?? fraction) * Double(stops - 1)).rounded())
                            lastStop = nil
                            withAnimation(reduceMotion ? DS.Motion.crossfade : DS.Motion.springSnappy) {
                                dragFraction = nil
                                selection = stop
                            }
                            onDrag(Double(stop) / Double(stops - 1))
                            onSnap(stop)
                        }
                )
            }
            .frame(height: knob)

            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .achooTypography(index == selection ? BrandType.strong : BrandType.metadata)
                        .foregroundStyle(index == selection ? DS.Colour.ink : DS.Colour.inkSecondary)
                        .frame(
                            maxWidth: .infinity,
                            alignment: index == 0 ? .leading : (index == labels.count - 1 ? .trailing : .center)
                        )
                }
            }
            .padding(.horizontal, BrandSpace.tight)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(labels.joined(separator: ", "))
        .accessibilityValue(labels.indices.contains(selection) ? labels[selection] : "")
        .accessibilityAdjustableAction { direction in
            let next = selection + (direction == .increment ? 1 : -1)
            guard labels.indices.contains(next) else { return }
            selection = next
            Haptics.play(.sliderStop)
            onDrag(Double(next) / Double(stops - 1))
            onSnap(next)
        }
    }
}

// From Screens/Settings/SettingsHome.swift
/// A purple-washed circle with the person's first initial.
struct ProfileAvatar: View {
    var size: CGFloat = 58

    var body: some View {
        Text(String(SampleProfile.name.prefix(1)))
            .font(.system(size: size * 0.38, weight: .regular))
            .foregroundStyle(BrandColor.accentDeep)
            .frame(width: size, height: size)
            .background(BrandColor.accentWash, in: Circle())
            .accessibilityHidden(true)
    }
}

// From Screens/Settings/ExportChoices.swift
/// The purple PDF mark on a light purple tile, over "Confirm your export".
struct PDFBadge: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(BrandColor.accentWash)
            .frame(width: 88, height: 88)
            .overlay {
                Image(systemName: "doc.fill")
                    .font(.system(size: 50))
                    .foregroundStyle(BrandColor.accent)
                    .overlay {
                        Text("PDF")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(BrandColor.onBrand)
                            .offset(y: 3)
                    }
            }
            .accessibilityHidden(true)
    }
}

// From Screens/Settings/ExportChoices.swift
/// A square tick: purple with a white check when on, an outline when off.
struct Checkbox: View {
    let isOn: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(isOn ? BrandColor.accent : Color.clear)
            .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(isOn ? BrandColor.accent : DS.Colour.ink, lineWidth: 1.5)
            }
            .overlay {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandColor.onBrand)
                    .opacity(isOn ? 1 : 0)
            }
            .frame(width: 22, height: 22)
            .animation(DS.Motion.fadeQuick, value: isOn)
            .accessibilityHidden(true)
    }
}
