# SmartCap restyle prompt: a modernist design system modelled on the Polestar app

Written December 10, 2026. This is the brief the restyle runs from. The checklist
at the bottom records what was done.

---

## Role

You are the designer-engineer on SmartCap, an iPhone prototype (SwiftUI, iOS 18,
Swift 6, XcodeGen) for a smart pill bottle used by someone starting an SSRI. Read
`SYSTEM_MAP.md` for the architecture and `PRODUCT_SYSTEM_MAP.md` for the agreed
product. Your job is to move the whole app from the soft Achoo look (lavender and
cream gradient, serif display type, 26-point rounded white cards, pill buttons) to
a flat, modernist system modelled on the Polestar app, and to make every screen
follow it.

## Why

The product is a calm instrument panel for one physical object. The Polestar app
does this well: one big status reading, a grid of large square tiles, one accent
colour that only means "this needs you", and nothing decorative. That restraint
suits a person with low energy: fewer shapes, fewer colours, fewer decisions.

## Standing rules (do not break these)

- No third-party dependencies.
- No drawn illustrations or SVGs. Leave named image slots; the user supplies art.
- Test mode stays on by default. Never place a real call or text to 988, 741741
  or 911. The debug menu can turn test mode off only behind a confirmation alert.
- Privacy: no medication name on the lock screen by default; mood never on the
  lock screen; nothing leaves the phone unless the person shares it; recognised
  label text is never stored.
- Medical and crisis copy stays in its own files, marked `// needs clinician
  review` or `// needs pharmacist review`. Do not reword it in this pass.
- Do not copy Polestar's brand: no Polestar name, logo, typeface (Unica is
  proprietary) or artwork. Borrow the layout patterns only.
- RealityKit and the 3D look are out of scope for this pass.
- Do not commit unless asked.

## Milestone 1: capture the reference

Search Mobbin (iOS) for the Polestar app and collect every distinct screen type:
home, vehicle or car tab, climate and charging controls, location or map,
profile, app settings, account, support, onboarding or login, empty and error
states. Save the screenshots into `design/polestar-reference/` with descriptive
file names and keep the Mobbin link for each.

## Milestone 2: analyse the layout and design

Write `design/polestar-reference/ANALYSIS.md`. For each captured screen record:

- **Grid and spacing:** margins, gutters, tile sizes, how much of the screen is
  status versus controls.
- **Shape:** corner radius (expect zero), borders, dividers, shadows (expect none).
- **Colour:** background, tile surface, ink, secondary ink, the accent, and
  exactly when the accent is used.
- **Type:** number of sizes, weights, alignment, how values pair with labels.
- **Components:** tile, list row with value and arrow, primary button, tab bar,
  toggle, radio option, header.
- **Behaviour:** what a tile tap does, what "···" does, how state changes show.

End with a rules list short enough to design from.

## Milestone 3: restyle the tokens

Change `AchooDesignSystem` so every screen inherits the look:

- **Colour:** a white page, light grey tile surfaces, near-black ink, one orange
  accent. Remove the lavender and navy gradient. Keep contrast at WCAG AA.
- **Shape:** every radius token becomes 0. Circles stay only where the thing is
  round by nature (a toggle knob, a mood face, a slider thumb, an avatar).
- **Depth:** no shadows. Separation comes from surface colour and hairlines.
- **Type:** one sans-serif family (the bundled Inter) for display and UI. Display
  sizes use regular weight; emphasis comes from size, not weight.
- **Light theme only** for this pass. Dark is a later option.

## Milestone 4: restyle the shared components

Buttons become full-width rectangles: ink fill for primary, hairline outline for
secondary, orange fill only when the action is what the person needs to do now.
Chips, segmented controls, progress bars, cards and sheets all lose their
rounding. List rows follow the Polestar row: label on the left, current value
and an orange arrow on the right, hairline below. The tab bar is icon-only.

## Milestone 5: change the layouts

- **Home** follows the Polestar home: a horizontal week calendar, then a status
  block (headline such as "Taken 8:12", "27 left" with a tablet bar, small
  medication name, a bottle image slot with a small battery tag), then a 2 × 2
  grid of square tiles: Bottle, Check-in, Nudge, Location. A tile turns orange
  only when it needs the person. Each tile has a "···" menu.
- **Tab bar:** Today, Journal, Help, Settings, icons only.
- **Settings** becomes four rows: Profile, Alarm, Light, Your space, each showing
  its current value and an orange arrow. Existing pages are regrouped under
  them; nothing already on Home is repeated.
- **Every other screen** (onboarding, medication setup, scan and placement,
  check-in, journal, support, debug) keeps its behaviour and takes the new
  tokens and components. Fix anything that looks wrong once the rounding and
  gradient are gone.
- **Lock screen Live Activity and widgets** take the same colours and shapes
  where the system allows.

## Milestone 6: verify

Regenerate the project if files were added, build for the simulator, run the
unit and UI tests, and fix what breaks. Launch with `-jumpTo home` and take
screenshots of Home, Settings, Check-in, Journal and one onboarding screen.
Look at each one and fix visual faults before calling it done.

## Milestone 7: record it

Update `SYSTEM_MAP.md`, `PRODUCT_SYSTEM_MAP.md` and the design audit notes so the
next agent knows the brand changed. Say plainly what was not done.

## Definition of done

- No screen shows the old gradient, serif display type, rounded cards or pill
  buttons.
- Home, tab bar and Settings match the layouts above.
- The app builds, tests pass (or failures are listed with the reason), and
  screenshots are checked.
- The checklist below is filled in honestly.

---

## Checklist

- [x] M1 Polestar screens captured from Mobbin into `design/polestar-reference/` (21 screens)
- [x] M2 `ANALYSIS.md` written with a rules list
- [x] M3 Tokens: colour (white page, grey panels, near-black ink, one orange accent; gradient removed)
- [x] M3 Tokens: radius and depth (every radius 0, no shadows)
- [x] M3 Tokens: type (Inter only, regular weight; the Inter weight bug fixed)
- [x] M4 Buttons (ink action bar with an orange arrow), chips, segmented control, progress, cards, sheets, fields
- [x] M4 Polestar list row (label, value, orange arrow, hairlines)
- [x] M5 Home in the Polestar layout with four tiles
- [x] M5 Icon-only tab bar: Today, Journal, Help, Settings
- [x] M5 Settings as Profile, Alarm, Light, Your space
- [x] M5 Remaining screens swept (they take the new tokens; pill shapes and rounded sheets squared)
- [x] M5 Live Activity and widgets (inherit the tokens: black panel, white text, orange accent)
- [x] M6 Simulator build passes
- [x] M6 Unit and UI tests: 216 unit tests and 4 UI tests pass (one UI test updated: "I took it" is now in the Bottle tile menu)
- [x] M6 Screenshots checked: Home, Settings, Profile, Journal, Help, Check-in, Welcome, Medication, dose sheet
- [x] M7 Docs and memory updated

## Not done in this pass

- **Built since:** the one-screen check-in (mood slider, symptom chips that tap
  through mild, strong and off, a folded note; it no longer opens by itself
  after a dose) and Hairline line icons (MIT, `Assets.xcassets/Icons`, used
  through `HL` in `Style/Icons.swift`).
- **Built since:** the Journal dashboard (`Screens/Mood/JournalScreen.swift`):
  one-line summary, this week's mood line over last week's, a day list and a
  week stepper; the check-in opens first, once a day, when today has none.
- The "Not taken
  yet" screen, the Control screen and the AllTrails-style Location screen from
  `PRODUCT_SYSTEM_MAP.md` are still to build. Today the Bottle tile opens the
  existing dose sheet and the Journal tab shows the existing "Your week so far".
- Nudge tile: tap plays the sound and the "···" menu sets the volume. Hold and
  drag for volume is not built.
- Dark theme, RealityKit.
- The welcome photo keeps its blue background because the supplied image has it.
- Lock screen and widgets were not checked on a device.

## Polish pass (December 10, 2026, using Emil Kowalski's skills)

Installed `emilkowalski/skills` into `.claude/skills/` and reviewed against
`emil-design-eng` and `apple-design` (both written for the web, translated to SwiftUI).

| Before | After | Why |
| --- | --- | --- |
| Springs with 0.75–0.85 damping (`DS.Motion`, `.cap`) | Critically damped (1.0), response 0.3–0.4 | Overshoot belongs only to motion the finger flung; menus and cards shouldn't bounce |
| Buttons and tiles dimmed on press, no size change | Scale 0.97–0.98 with a 120 ms ease-out | Press feedback should be instant and physical |
| A 1 px border round every grey panel | No border; grey on white does the separating | Two separators for one edge is noise |
| Home headline "Next dose around 8:10" squeezed to fit | "Next 8:10" | A status figure should be short enough to read at a glance |
| Tile grid at a fixed 284 pt | Rows grow with Dynamic Type (140 pt minimum) | Large text would have been clipped |
| Empty 44 pt bar above "Settings" on the tab | Bar only on pushed pages | Dead space at the top of a root screen |
| Journal line drawn over 0.6 s ease-out | 0.4 s strong ease-out (0.23, 1, 0.32, 1) | Keep UI motion under 300–400 ms |
| Image slot names wrapped mid-word | One line, scaled to fit | Placeholders shouldn't look broken |

Left as is: no animation on tab switches (used many times a day); the week
strip's filled day circles (they carry the dose data); `CapArt`'s bouncy cap
spring (it's illustration, not UI).

## Remaining screens (December 10, 2026)

Built in `Screens/Bottle/BottleScreens.swift`, all in the same look:

- **Control** ("Your bottle"): state image slot, status pair, three round
  controls (Find rings and flashes; Light taps on/off, hold opens Light
  settings; Sound taps Smart nudge on/off, hold opens Alarm), then rows: Where
  is it, Quiet for today, Battery, Tablets, Device. Reached from an upcoming
  Bottle tile, the Bottle tile's menu and the battery tag.
- **Find my bottle**: the scanned home with the bottle's spot pulsing, and a
  bottom panel ("6 m │ Kitchen table") that opens to Ring, It's not here and
  Last seen. Shows "Right here" when you reach it. Replaces `LocateScreen`.
- **Not taken yet**: for a missed dose or a window that ended unseen. "I took
  it" records it and the Confirmation plays in place.
- **Confirmation**: "Taken", time and count, "Log how you feel", "Back home",
  "That wasn't a dose".
- **Nudge tile**: hold, then drag up or down to set the volume.
- **Check-in**: "Other" asks for your own word; a low-energy setting (Alarm →
  Check-ins) shows only the mood slider.
- New settings: `CapSettings.smartNudge`, `CapSettings.quietUntil`,
  `SetupState.lowEnergyCheckIn`. New image slots: `art.bottle.idle`, `.due`,
  `.open`, `.missed`, `.taken`.

Still not built: the moving "You" marker, dotted path, compass and view
buttons on Find my bottle (they need the RealityKit pass); the bottle's light
colour (the cap has no colour setting); "Did you take it?" as its own prompt;
a separate Uber-style live dose screen (the existing dose sheet does this job).
