import AchooDesignSystem
import SwiftUI

/// #2. A tip card on Home, once, from two days after onboarding. Best
/// Buy's tip card: a small icon, one line, a link and ✕.
struct RefillBanner: View {
    let onSetUp: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: BrandSpace.small) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(BrandColor.accentDeep)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(RefillCopy.bannerBody)
                    .achooTypography(BrandType.metadata)
                    .foregroundStyle(DS.Colour.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Haptics.play(.buttonPress)
                    onSetUp()
                } label: {
                    Text("Set up refills")
                        .achooTypography(BrandType.strong)
                        .foregroundStyle(BrandColor.accentDeep)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("banner.refill.setUp")
            }

            Spacer(minLength: 0)
        }
        .padding(.leading, BrandSpace.medium)
        .padding(.top, BrandSpace.medium)
        .padding(.bottom, BrandSpace.micro)
        .padding(.trailing, BrandSize.touch)
        .frame(maxWidth: .infinity, alignment: .leading)
        .settingsCard()
        .overlay(alignment: .topTrailing) {
            Button {
                Haptics.play(.select)
                onClose()
            } label: {
                HL.close.view(size: 14)
                    .foregroundStyle(DS.Colour.ink)
                    .frame(width: BrandSize.touch, height: BrandSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
            .accessibilityIdentifier("banner.refill.close")
        }
    }
}
