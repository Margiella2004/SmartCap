# Achoo Design System for iOS

This local Swift package contains the SwiftUI implementation of the Achoo design system. It targets iOS 18 and later. The SmartCap app target links this package locally. Home follows the returning-user Achoo layout with SmartCap’s own date, cap, and medication information.

In SmartCap, import `AchooDesignSystem` in SwiftUI files that use it. For a different app target, add this folder as a local package in Xcode.

```swift
import AchooDesignSystem
import SwiftUI

struct VisitActions: View {
    var book: () -> Void

    var body: some View {
        AchooCard {
            VStack(alignment: .leading, spacing: AchooTokens.Space.medium) {
                AchooText("Choose your visit", AchooTokens.Typography.section)
                AchooAction("Continue", icon: .arrow, action: book)
            }
        }
        .padding(.horizontal, AchooTokens.Space.page)
        .background { AchooBackdrop(.workflow) }
    }
}
```

| Source | What you can use and edit |
|---|---|
| [Tokens.swift](Sources/AchooDesignSystem/Tokens.swift) | Semantic colors, spacing, radii, sizes, shadows, and workflow or brand surface. The reference phone grid is 402 wide with 24-unit gutters. |
| [BrandGradient.swift](Sources/AchooDesignSystem/BrandGradient.swift) | Both authored color ramps. The backdrop uses a horizontal blend between the ramps. |
| [Typography.swift](Sources/AchooDesignSystem/Typography.swift) | Forum display, Manrope UI, and the source Inter and Arimo finance roles. Each role carries point size, line height, tracking and weight. Custom fonts and licenses are bundled. |
| [Controls.swift](Sources/AchooDesignSystem/Controls.swift) | Cards, actions, icon buttons, badges, search and text input, segmented control and progress steps. |
| [CareComponents.swift](Sources/AchooDesignSystem/CareComponents.swift) | Home search, clinician rows, appointment cards, task variants, provider cards, dates and times. |
| [BookingComponents.swift](Sources/AchooDesignSystem/BookingComponents.swift) and [Composition.swift](Sources/AchooDesignSystem/Composition.swift) | Care options and chips, insurance picker and form, photo slots, support and invitation, notes, review, confirmation, template tile, and disclosure card. |
| [CostComponents.swift](Sources/AchooDesignSystem/CostComponents.swift) | Cost breakdown and add/remove states, animated estimate ring, deductible projection, and coverage summary. |

The asset catalog contains the 68 resolved solid-color definitions with their Figma source names encoded in asset names. Use `AchooTokens.figmaColor("color/ink")` for direct lookup or a semantic role such as `AchooTokens.Palette.ink` within a component. The package also includes the complete 73-definition and 121-typography-run inventories as JSON, available through `sourceDefinitionsURL` and `sourceTypographyURL`. The typography API exposes role-based defaults, and `AchooTypeToken` lets callers set their own metrics. SwiftUI supplies native text layout and Dynamic Type. Line spacing approximates the authored line height from each font’s metrics.

Callers supply clinician portraits, data, bindings, and product actions. The library provides visual states and interaction surfaces. For an estimate screen, connect both the ring and the breakdown to the same set of selected service IDs. The breakdown shows remove buttons only in Edit mode. It computes row percentages from the same costs used by the ring. The coverage card derives phase from the supplied spending thresholds. Dollar amounts are examples supplied by the host app.

The package ships original Figma glyphs where reusable exports were available. Unfilled portrait slots accept optional images. Close uses a darker visible glyph, and compact controls add a larger invisible hit area where layout permits. Layouts grow with content and adjust date/time grids at accessibility text sizes. Dynamic rings use native drawing, so their segment lengths match the input costs and the reveal can honor Reduce Motion.

Build directly with Xcode from this folder:

```sh
xcodebuild -scheme AchooDesignSystem -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```
