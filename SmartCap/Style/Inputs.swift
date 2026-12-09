import AchooDesignSystem
import SwiftUI

/// A quiet, filled search field.
struct SearchField: View {
    @Environment(\.palette) private var palette
    @FocusState private var hasFocus: Bool
    @Binding var text: String
    var prompt = "Search"

    var body: some View {
        HStack(spacing: 10) {
            AchooIcon.search.view(size: 22)
            TextField(prompt, text: $text)
                .achooTypography(BrandType.searchLabel)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .tint(palette.ink)
                .focused($hasFocus)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, text.isEmpty ? 14 : 2)
        .frame(minHeight: BrandSize.search)
        .background(palette.card, in: RoundedRectangle(cornerRadius: BrandRadius.search))
        .overlay {
            RoundedRectangle(cornerRadius: BrandRadius.search)
                .strokeBorder(hasFocus ? palette.ink : palette.controlLine, lineWidth: hasFocus ? 2 : 1)
                .allowsHitTesting(false)
        }
    }
}

/// A minus button, a number, and a plus button.
struct CountStepper: View {
    @Environment(\.palette) private var palette
    @Binding var value: Int
    let range: ClosedRange<Int>
    let label: String

    var body: some View {
        HStack(spacing: 14) {
            Button {
                value = max(range.lowerBound, value - 1)
            } label: {
                Image(systemName: "minus")
            }
            .disabled(value <= range.lowerBound)

            Text("\(value)")
                .achooTypography(BrandType.fieldValue)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
                .frame(minWidth: 40)

            Button {
                value = min(range.upperBound, value + 1)
            } label: {
                Image(systemName: "plus")
            }
            .disabled(value >= range.upperBound)
        }
        .buttonStyle(RoundIconButtonStyle())
        .buttonRepeatBehavior(.enabled)
        .animation(.cap, value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(range.upperBound, value + 1)
            case .decrement: value = max(range.lowerBound, value - 1)
            @unknown default: break
            }
        }
    }
}
