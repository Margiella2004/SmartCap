import AchooDesignSystem
import SwiftUI

// Rows and groups shared by the settings-style pages (Control, history, refills).

struct SettingsGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        _VariadicView.Tree(DividedRows()) { content }
            .background(BrandColor.card, in: RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: BrandRadius.card, style: .continuous)
                    .strokeBorder(BrandColor.cardBorder)
            }
    }

    private struct DividedRows: _VariadicView_MultiViewRoot {
        func body(children: _VariadicView.Children) -> some View {
            VStack(spacing: 0) {
                ForEach(children) { child in
                    child.padding(.horizontal, BrandSpace.page)
                    if child.id != children.last?.id {
                        Rectangle().fill(DS.Colour.line).frame(height: 1)
                            .padding(.horizontal, BrandSpace.page)
                    }
                }
            }
        }
    }
}

/// A row on its own card that starts something: a plus, a title and one line.
struct SettingsRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.55 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

