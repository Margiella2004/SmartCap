# SmartCap design system v3 (from Figma): analysis and plan

Analysed December 12, 2026 from ten frames in the Figma file `t8iDP4U3ZD4GYikvq4ebLE`.
Approved for the whole app on December 12, 2026. See "Built" at the end.

## The ten screens

| Frame | Screen | App screen today |
|---|---|---|
| 169:8050 | Welcome: bottle render, "Let's set up your cap", Begin setup | `WelcomeScreen` |
| 169:7859 | Add a medication: title, body, search field + camera button at the bottom | `AddMedicationScreen` |
| 169:7885 | Possible matches: one white card "Sertraline / Zoloft ›" | search results in `AddMedicationScreen` |
| 169:7978 | Choose medication strength: radio card + "Custom dosage ›" card | `MedicationStrengthScreen` |
| 169:8118 | Which room: isometric white room render + radio card "Which space" | `SpaceTypeScreen` / `RoomSuggestionScreen` |
| 174:10411 | Does this look correct: routine timeline in a bottom sheet, times on the left, "Add medication here" slots | `RoutineListScreen` / `PlaceDoseScreen` |
| 174:10820, 185:321 | Check-in: date title, five mood tiles, symptom chips, notes (two copies of one frame) | `CheckInScreen` |
| 176:10972 | Check-in detail: big mood face, "I am feeling: Okay", symptoms, notes, on a lavender page | new (second state of check-in) |
| 179:790 | Journal: week mood bars with faces, "This week" chip, "This week's logs" timeline sheet with symptoms and notes | `JournalScreen` |

## The system, as the screens use it

**Look:** soft and rounded, a warm off-white page, white cards, one purple. It
moves away from the Polestar look (square, orange, grey tiles).

### Colour
| Role | Value seen | Proposed token |
|---|---|---|
| Page | #F7F7F7 | `paper` |
| Card / sheet | #FFFFFF, #FDFDFC | `card` = #FFFFFF |
| Card edge | light grey hairline (#E4E7DE) | `cardBorder` = #E8E8E8 (neutral, not green) |
| Ink | #1C2920, #101010, #19191A, #060707 | `ink` = #19191A (one value) |
| Secondary text | #757575, #19191A at 63% | `secondary` = #757575 |
| Muted (dashed slots) | #687264, #738578 | `muted` = #8A8A8A (neutral) |
| Primary purple | #9C63FF, #9D61FB | `accent` = #9C63FF |
| Purple, deep | #743DD0, #853AFA | `accentDeep` = #743DD0 (button edge, selected chip, text on light purple) |
| Purple, light | #D0B7FA | `accentSoft` = #D0B7FA (current item, notes bar) |
| Purple, wash | lavender page on the "I am feeling" screen | `accentWash` = #EBDDFD (to confirm from Figma) |
| Chip | light grey | `chip` = #F1F1F1 |
| Chart: other days | light blue / light lilac bars | `chartQuiet` (to confirm) |

### Type (one family: Inter)
| Role | Seen | Proposed token |
|---|---|---|
| Display | 28 / 33, Medium, tracking −1 ("Does This Look Correct?") | `display` |
| Title (welcome) | ~26, Regular | merge into `display` |
| Section | 18 / 24 ("Mood", "Symptoms", "Confirm or edit") | `section` |
| Row title | 18.25 Medium ("Wake Up"), 16 (radio rows) | `rowTitle` = 17 / 22 Medium |
| Body | 15 / 22 | `body` |
| Button | 15 / 20, SemiBold | `action` |
| Chip | 14 / 19 | `chip` |
| Label / meta | 13 / 19 ("Sertraline", "Whats your Dosage") | `meta` |
| Caption | 12 ("50 mg"), 10.5 (timeline hours) | `caption` = 12, `tiny` = 11 |

Highlight in titles: part of the title in purple ("How are you feeling today? **Wed, March 6**").

### Shape and depth
| Element | Seen | Proposed |
|---|---|---|
| Primary button | 56 tall, radius 16, purple, 5 pt deep-purple edge under it | `Radius.button` = 16, `buttonEdge` = 5 |
| Cards (radio list, matches) | radius ~20, 1 pt border | `Radius.card` = 20 |
| Option / current timeline item | radius 16 | `Radius.option` = 16 |
| Icon and mood tiles | 54 × 54, radius 15 (squircle) | `Radius.tile` = 16 |
| Dashed "add" slot | radius 20, 1 pt dashed muted | uses `Radius.card` |
| Chips | 42 tall, radius ~8 | `Radius.chip` = 8 |
| Bottom sheet | radius 38, grabber 49 × 5, soft top shadow | `Radius.sheet` = 38 |
| Back button | 36 circle, white, 1 pt border | round by nature |
| Search field | 58 tall capsule, white, border; camera button 58 circle | capsule |
| Shadows | only the sheet's soft top shadow | one `Depth.sheet` token |

### Spacing
- Page margin: 24 (screens use 21, 22, 24 and 13 for card blocks; standardise on 24, cards at 16 from the edge).
- Card inner padding: 24 sides; radio rows 52 tall with hairlines.
- Gaps: 6 between chips, 12 inside groups, 24 between sections.
- Header: back button left, medication name and strength centred (13 / 12), on every setup step.

### Components the screens share
1. **Primary button** (purple, edge, centred label + arrow), pinned above the home indicator.
2. **Back button** (white circle) with the **medication context** title.
3. **Radio card**: purple section label, rows with hairlines, purple radio when selected.
4. **Disclosure card**: one-line white card with "›" ("Custom dosage", "Sertraline / Zoloft").
5. **Search bar + camera button** pinned to the bottom.
6. **Chip**: grey, selected = deep purple fill with white text, state word inside ("Nausea strong", "Tired mild").
7. **Mood tile**: purple squircle with a face, word under it (five in a row).
8. **Timeline row**: time on the far left, purple icon tile, time over title + room in grey; dashed connector; current item in light purple; dashed "Add … here" slot.
9. **Bottom sheet card**: white, radius 38, grabber, title inside.
10. **Week bars**: one tall rounded bar per day, face on top, today in purple.

## What's messy, and the fix

| Found | Fix |
|---|---|
| Three fonts mixed: Inter, Manrope ("Confirm or edit", "Add Medication here", header) and SF Pro | Inter everywhere; SF Symbols or Hairline only for icons |
| Four inks (#1C2920, #101010, #19191A, #060707) and green-tinted greys | One ink #19191A, neutral greys |
| Two purples for the same job (#9C63FF / #9D61FB, #743DD0 / #853AFA) | One of each |
| Margins 13–24 | 24 page, 16 for full-width cards |
| Radii 15, 16, 16.1, 18, 20.3, 28, 38 | 8 / 16 / 20 / 38 and circles |
| Every button says "Begin Setup" | Real labels per screen (Continue, Save, Confirm) |
| Placeholder copy: "terrible" ×5, "Friend / Family" in dosage, "Custome Doage", "Whats your Dosage", "This Weeks Logs", "monday" | Real content; fix spelling and capitals |
| Title case varies ("Does This Look Correct?" vs "Let's set up your cap") | Sentence case |
| Figma styles still named "SmartCap current" (Manrope) and "December 10" (Inter) | Rename to one set once tokens are agreed |
| 174:10820 and 185:321 are the same frame | Keep one |

## How it maps onto the code

The tokens live in `AchooDesignSystem` and every screen reads them, so most of
the change happens in one place:

1. **Tokens** (`Tokens.swift`, `Typography.swift`): new palette, Inter scale
   above, radii back on (by role, not zero), one sheet shadow, button edge.
2. **Shared components** (`Controls.swift`, `Style/*`): `AchooAction` becomes the
   purple button with an edge that drops on press; new `BackCircle`,
   `MedicationContextHeader`, `RadioCard`, `DisclosureCard`, `BottomSearchBar`,
   `MoodTile`, `TimelineRow`, `SheetCard`, `WeekBars`; `SymptomChip` restyled.
3. **Screens in the ten frames**, in flow order: Welcome → Add medication →
   Possible matches → Strength → Which room → Does this look correct →
   Check-in (+ "I am feeling" state) → Journal.
4. **Screens not in Figma yet**, restyled by the rules: Home (tiles become white
   radius-20 cards; purple replaces orange for "needs you"), tab bar, Settings
   rows (inside white cards), Control, Find my bottle, Not taken yet,
   Confirmation, Help, scan and AR screens, sheets.
5. **Check and record**: build, unit and UI tests, screenshots on the 13 mini,
   update `SYSTEM_MAP.md`, `PRODUCT_SYSTEM_MAP.md` and memory.

## Behaviour changes the Figma implies (confirm before building)

- **Check-in** goes from a mood slider to five mood tiles, then a second state
  ("I am feeling: Okay" on a lavender page) with symptoms and notes.
- **Journal** goes from the line chart to week bars with faces, plus a timeline
  of logs with symptoms and notes per entry.
- **Routine confirm** becomes a timeline in a bottom sheet with "Add medication
  here" slots between activities.

## Needed from you

- **Images:** Figma refused to export the bottle and room renders to disk. To
  pull them, add a folder (for example `SmartCap/design/figma-assets`) under
  Figma → Dev Mode → MCP → Allowed directories. Otherwise they stay as named
  image slots.
- **Exact hex values** for the lavender page and the light-blue chart bars (they
  aren't Figma variables yet).

## Built (December 12, 2026)

- **Tokens:** v3 palette, Inter scale, radii by role, the sheet shadow and the
  button edge, in `AchooDesignSystem`.
- **Components:** purple edge button (`AchooEdgeButtonStyle`), `BackCircle`,
  `MedicationContextTitle`, white rounded cards and fields, grey chips that
  turn deep purple, rounded choice buttons, settings cards.
- **Whole app:** every rounded shape and card border is back; screens take the
  new colours and type through the tokens.
- **Home:** white tiles with purple icon tiles, purple when they need you;
  purple week strip and tablet bar.
- **Setup steps:** round back button and the medication name and strength in
  the nav bar.
- **Check-in:** Figma layout: title with the purple date, five mood tiles,
  symptoms card, notes card.
- **Journal:** title with the purple week, week chip, week bars with faces,
  "This week's logs" sheet with symptom chips.

Not yet built from the Figma: the "I am feeling" second state of the
check-in, the routine timeline in a bottom sheet with "Add medication here"
slots, the
radio-card layout on the strength and room steps (they keep today's list
rows), and the images (Figma blocks the export until a folder is allowed).

## Onboarding header and titles (December 12, 2026)

- **Progress:** four short purple segments in the nav-bar row, right of the
  round back button (soft grey circle, no border). Each segment fills in turn.
  It stays still while the steps slide. During setup it replaces the centred
  medication name.
- **Titles:** centred, 26 / 31 regular, tracking −0.7 (`onboardingTitle`), with
  a 15 / 21 grey line under them (`onboardingMessage`), 24 below the nav bar and
  32 above the content. Used by every `Screen` / `StepScreen` and the custom
  setup screens (Welcome, Add medication, Type of place, Routine, Where it fits,
  Anchor time, Add cap).
