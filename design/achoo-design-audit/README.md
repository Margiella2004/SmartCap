# Achoo design system audit

This audit documents the interface in the “Achoo- Jonathan Ramesh” section of the supplied Figma file. It describes the observed design, measures the component anatomy and state changes, and separates reusable rules from inconsistencies and draft material. Measurements are Figma canvas units, rounded for readability here. Percentages and ratios are derived from authored bounds. The linked board is the source for this audit. [Open the Figma section](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-645)

![Overview of the Figma board](references/overview.png)

## 1. Read the board in groups

| Area | What belongs to it | Source |
|---|---|---|
| Home and appointment preparation | First visit, carrier selected, insurance details saved, booked, important, all set, task arrangements, and coverage cards | [Home set](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-646) · [Home anatomy](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6243) |
| Insurance entry | Featured carrier picker, all-carrier list, no matches, manual entry, and photo controls | [Picker](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1548) · [Lookup and entry variants](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1171) |
| Care discovery and booking | Care type, reason, search failure, provider results, profile, availability, support, insurance confirmation, note, review, booked | [Care type](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2702) · [Review](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4720) |
| Calculator and coverage | Intro, insurance, template picker, provider estimate confirmation, empty and populated calculator, lab detail, deductible, coverage help | [Calculator flow](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1675) · [Calculator and deductible states](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5352) |
| Appointments and planning | Appointment list and upcoming states, separate architecture map, sketches, notes and research screenshots | [Appointments experiments](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4994) · [Architecture](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4903) |

The architecture map describes entry from Home into search or calculation. The screen families clarify the routes. Search asks for care type and reason, then moves through results, profile and availability into booking. Parent support can be skipped, while insurance confirmation and the doctor note have distinct screens. Review collects the chosen details and booking confirmation surfaces the next action. Calculator setup branches between a prior appointment and a fresh estimate. The populated path shows a clinician and service breakdown before the interactive estimate. The calculator and deductible share information but present different questions. The calculator estimates the selected visit. The deductible screen explains where spending falls within the plan.

The board repeats several phone frames at different heights and includes labels, unfilled portrait/image layers, loose callouts and outside references. The measurements appendix preserves these nodes and identifies their parents. This document treats a repeat with the same anatomy as a state or placement example and measures any visible geometry changes separately.

## 2. Brand foundations

### Color and themes

| Role | Observed color | What it does |
|---|---|---|
| Brand ink | `#1C2920` | Dark forest green for most product text and dark actions |
| Strong neutral | `#111111` | Near-black type in some imported cards |
| Supporting ink | `#374439` | Body details and the dark service tile in a pending task |
| Quiet field label | `#58705B` | Location and insurance labels on white |
| Primary action | `#C7F34A` | Find care, active time selection and decisive actions |
| Workflow surface | `#F7F5ED` | Warm, low-chroma backdrop for discovery and booking |
| Brand canvas base | `#F2EEE8` | Lower part of the purple gradient, separate from the warm workflow surface |
| Card | `#FFFFFF` | Content containers, provider cards and fields |
| Insurance sheet | `#FFFEFB` | Slightly warmer modal paper |
| Card edge | `#E4E7DE` | Booked card’s measured 1-unit border |
| Control edge | `#788575` | Stronger 1-unit border on white search fields |
| Quiet action surface | `#F5F5EE` | Circular card link and other low-emphasis controls |
| Prepared and progress | `#688269`, `#DEDEDB` | Complete and unvisited segments |
| Quiet progress and selector surfaces | `#EEF0E8`, `#F3F1F6` | Deductible tracks and calculator switch |
| Warning panel | `#F3EDD0` | Appointment “Important” guidance |
| Next action panel | `#EEF1DC` | Confirmation’s action badge and consultation prompt |
| Close treatment | `#9BD631` on `#F5F5F5` | Small lime X on quiet circle |

The design has an expressive purple surface and a quieter warm surface. Home, the calculator and the booked reveal use the expressive backdrop. Long decision sequences use warm paper and white cards, letting selection, actions and warnings carry color. These are documented treatments. The inspected file returned zero local variable collections, while the selected section exposes 73 resolved variable/style definitions, including references imported into the file. This read does not establish an authored dark mode. See [resolved definitions](figma-variable-definitions.csv).

The backdrop is an editable vector composition. Two 16-stop vertical color ramps combine through a horizontal mask group. The first starts at `#E7E1FF` and reaches `#E5CBFF` at 30.63%. The second starts at `#E6D7FF` and reaches `#E8C2FF` at the same position. Both resolve to `#F2EEE8` by 43.92% of the gradient axis and hold that color through the end. The authored gradient layer is 402 × 874, including on some longer scrolling frames. The mask, transition and canvas base produce the look together. Exact stops, alpha and transform are in the [gradient data](brand-gradient.json).

### Typography and hierarchy

| Level | Family and weight | Size / line height | Line-height ratio | Observed role |
|---|---|---:|---:|---|
| Hero / screen title | Forum Regular | 40 / 44 | 1.10 | “Local doctors.”, “Your insurance.”, calculator and major screen titles. Tracking typically −0.65 |
| Returning welcome | Forum Regular | 36 / 38.88 | 1.08 | Two tight display lines. Tracking −0.65 |
| Sheet heading | Forum Regular | 36 / 39.6 | 1.10 | Insurance details; zero measured tracking on these runs |
| Long heading / detail title | Forum Regular | 34.4 / 37.84 | 1.10 | Lab Work and the optional support heading. Tracking −0.65 |
| Main finance value | Forum Regular | 48 / 52.8 | 1.10 | Main estimate and spend values, including the approximation mark. Tracking −1 on measured styles |
| Secondary finance value | Forum Regular | 36 / 39 | 1.08 | Clinician estimate and coverage amounts in selected specimens |
| Section title | Forum Regular | 24 / 26.5, 28.8 or 36 | 1.10–1.50 | Tasks, appointments and calculator headings. Tracking typically −0.3 |
| Compact finance heading | Forum Regular | 22 / 32 | 1.45 | Additional costs and deductible labels in selected calculator variants |
| Form or search value | Manrope Semibold | 16 / 24 | 1.50 | New York and insurance values |
| Primary action | Manrope Medium | 16 / 24 | 1.50 | Find care and family CTA pattern |
| Lead copy | Manrope Regular | 15 / 22.5 | 1.50 | Home supporting line |
| Reading text | Manrope Regular | 14 / 21 or 23.1 | 1.50–1.65 | Form hints, guidance and multi-line question copy |
| Card action/title | Manrope Medium or Semibold | 14 / 21 | 1.50 | Document title vs. service title and selected values |
| Document guidance | Manrope Regular | 13 / 20.8 | 1.60 | Wraps before the nested card action |
| Schedule metadata | Manrope Regular | 13 / 19.5 | 1.50 | Date and time beneath the clinician name |
| Status and footnote | Manrope Medium / Regular | 12 / 18 | 1.50 | Status pills vs. saving information |
| Progress label | Manrope Regular | 11 / 16.5 | 1.50 | Booked, Documents, Ready |
| Dense availability label | Manrope Regular | 9 / 12 | 1.33 | Today and Full on date tiles |
| Finance switch | Inter Medium | 12 / 18 | 1.50 | Calculator / Deductible, tracking −0.2 |
| Finance threshold | Inter Semibold | 14 / 17 | 1.21 | Dollar thresholds in the coverage card |
| Finance phase label | Arimo Regular | 13 / 15.6 | 1.20 | Deductible, Coinsurance, Fully covered |

Display type carries the goal of the screen or the single number to remember. Sans body text carries decisions, timing and evidence. Compare the first Home state, where the 40-unit promise leads, with the calculator, where the 48-unit estimate takes over. A 40-unit headline is 2.67× the 15-unit Home subtitle. A 48-unit amount is 4× the 12-unit annotation. These high ratios allow weight to remain restrained on headings.

The repeated 24-unit section size has multiple line heights. A single style name should not hide those differences. Multi-line instructions, subtle metadata and compact labels have separate reading needs. The type inventory includes fractional imported styles such as the 10.6875-unit “add,” and two SF Pro glyph runs. Architecture labels and desktop review captions occur in the extract as well. Their sizes do not establish an app type role. [Full typography inventory](typography-inventory.csv)

### Spacing, proportions, borders and depth

| Pattern | Measured relationship |
|---|---|
| Phone reference | 402 × 874, width/height 0.460. Many presentation wrappers are 938 high because they add a 48-unit external label and 16-unit gap. Long phone frames continue below the viewport. |
| Main content | 24 + 354 + 24 = 402. Content is 88.06% of frame width. The 66-unit mock status bar is 7.55% of the reference height. |
| Temporary exception widths | Calculator ring card is 358 wide, 89.05% of the frame. Booking review uses 20-unit margins and a 362-wide column, 90.05%. The insurance picker is 378 wide, 94.03%. |
| Card content widths | 354 minus 17 per side gives 320 (90.40%). Minus 19 gives 316 (89.27%). Minus 21 gives 312 (88.14%). Some profile panels use 308 (87.01%). |
| Small separation | 4–10 units between segmented controls, progress divisions, icon + label, date cells and compact choices. |
| Medium separation | 12–20 units between form slots and within a module. Measured examples include 12/18 in the search stack, 16 in the appointment banner, and 20 between provider cards. |
| Section rhythm | 20–30 units are common around section changes. Examples include 28 before the home remaining task section and between review sections. Landing intro to expanded search is 30. Some long screen offsets are manually placed and vary. |
| Corner ladder | 6 for spending tracks, 10 for the task service tile, 14–16 for small pills/selector wells/callouts, 18 for inputs and time chips, 20 for search and appointment guidance, 24–28 for cards, 32 for sheets, 40 for most phone mock shells. |
| Primary CTA | 354 × 56 on the main grid. The 28 radius equals half of the height. Width/height 6.32. The fill carries most of the emphasis. |
| Surface depth | Main booked card uses a 1-unit edge and a y4 / blur16 shadow at about 1.6% opacity, `#203728`. Find care uses y5 / blur12 at 4%. Floating nav uses y4 / blur24 at 3%. |
| Authored hit sizes | Several chevrons and nested CTAs occupy 40-unit boxes, close/back controls are typically 44, and the small calculator actions are 28 tall. A native handoff can retain those visual sizes while giving controls at least a 44 × 44 hit region. |

Twenty-four is the strongest page rhythm, with module-specific insets in the high teens and low twenties. Observed values such as 17, 19 and 21 are retained here. Replacing them all with a single mathematical grid would change the measured composition.

## 3. Component anatomy and state behavior

### Home welcome, search and navigation

![First-time home reference](references/home.png)

**Welcome.** The first-time intro is 354 × 126.5 at (24,34) inside the post-status content. Its 88-high Forum display stack is two 44-unit lines. Supporting copy starts 16 below the display box, followed by a 30-unit break before search. Returning headings use a 354 × 77.75 two-line block at 36 / 38.88. The compact search appears first so the welcome and next appointment can share the upper viewport. The anatomy board distinguishes a first-time greeting, a returning greeting and a return within 24 hours. [First-time](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-649) · [Returning](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-777)

**Expanded search.** The 354 × 218 stack is query 62 + gap 12 + option row 70 + gap 18 + action 56. Query is white with radius 20 and a 1-unit control edge. Its search glyph is 22 square at x19, then 12 units to the text origin. The option row has two 172-wide cards and a 10 gap. Each is 48.59% of the content width. Both use 20-square icons, stacked label and value, and an extra 19-square check only for saved details. “Carrier selected” can show a separate member ID prompt. Selection and saved details remain distinct states. [Expanded search](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-665) · [Saved variant](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-734)

**Compact search and nav.** The compact 354 × 92 search is a 44-high query, an 8 gap and 40-high content-sized chips. The example chips measure 149 and 93.18 wide, 8 apart. Labels collapse to values and the oversized Find care CTA is hidden. Some returning specimens include a 280 × 64 floating Home / Calculator bar with radius 34. That’s 69.65% of the viewport width. Its absence from the inspected first-time screen is a state difference on this board. [Compact search](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-836) · [Nav](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-873)

### Appointment cards and tasks

![Important appointment reference](references/appointment-important.png)

**Booked and important.** Both 354 × 381.09 cards use radius 26, a 17-unit edge inset and a 320-wide inner grid. The 40-high top strip balances a 29-high pill and a 40-square shortcut. The provider row starts at y73, has a 64-square portrait slot and a 12 gap before the 244-wide label block. The 320 × 32.5 progress module starts at y159, 22 after the provider row. It uses three ~102.67 × 6 tracks and two 6 gaps. Labels are above the track in equal thirds. The banner begins 20 below the progress wrapper. It is 320 × 152.59, radius 20, padding 16 and a 288-wide text area. Its icon is 17 square and its nested action is 128.66 × 40. The important state shifts from quiet missing-document guidance to a yellow warning while preserving the grid. The portrait slot in the exported important specimen appears blank. [Booked](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6190) · [Important](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6532)

**Ready, empty and multiple.** Ready prioritizes completed preparation and the next appointment. There is a 354 × 240 returning-home specimen and a separate 354 × 364 card exploration. The empty schedule-first card has the same 354 width and 381.09 height as the large booked cards, with centered 78-high display type and a 128.66 × 40 action. The compact first-time 402 × 874 Home frame contains no visible appointment card. The 354 × 453 multi-appointment card adds a 320 × 10 pagination strip, 62 × 30 provider avatars and a 320 × 204 next-step panel. Treat the count and selected appointment as data for that variant. [Ready](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5179) · [Ready exploration](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6575) · [Empty](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6233) · [Multiple](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6141)

**Tasks.** The home single task is 354 × 106 at radius 26. A roughly 202-wide title/subtitle pair sits at x21 and a 47.32-square artwork slot sits at the far right. Assigned task specimens are 354 × 121/122 at the same radius. Both have a 320-wide clinician line and 32-square portrait. Pending uses a dark 36-square service tile and a 51 × 26 “To do” pill with “Not started.” The measured completed card has a 67 × 26 “Done” pill and “Completed,” omits the dark tile, and reserves a 16-square chevron. A compact task group is three 77-high cards with 10 gaps. Another 354 × 289 group uses a shared 320 × 48 clinician header and three 320 × 74 entries, which avoids repeating the assignee. [Pending](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6432) · [Completed](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6451) · [Compact group](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6467) · [Grouped assignee](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6494)

### Insurance selection and entry

![Featured insurance picker reference](references/insurance-picker.png)

**Featured picker and lookup.** The 378 × 842 sheet is inset 12 at either side inside the phone, radius 32 on warm white. Scroll area is 378 × 778. Sticky self-pay occupies 64, or 7.60% of the sheet height. Inside the scroll area, 22 each side leaves 334. The hierarchy is close 44, section heading at 36 / 39.6, search 334 × 54, featured label, full-width “Add yours” 334 × 78, then carriers and the complete alphabetical list. The featured grid uses 162 × 78 tiles in two columns, with 10 gaps in both directions. This yields 48.50% width per tile and a 2.08 aspect ratio. Brand/logo slots are circular and 48 square in the search screenshot. “Add yours” also uses a 48-square circular lead glyph. Some carriers have empty logo slots in the source. The alphabetical option row is 48 high. No matches has its own screen specimen. [Featured picker](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1594) · [No matches](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1172)

**Manual form and booking confirmation.** The manual entry specimen is 402 × 889 with radius 32 and warm white. Company and Member ID each measure 330 × 56, corner 18, internal horizontal inset 14. Label-to-control spacing is 8, and the inspected spacers between field blocks are 28. The save action has a disabled example requiring both values, separate from optional photo attachment. In the booking context the form is a 354-wide module with a 354 × 363 white entry card, radius 26, a 312 × 36 title/action line and two 312 × 65.5 label/input stacks. The two photo wells each measure 154 × 123. Capture, validation and saved confirmation need their own authoring states. A carrier name alone is the lookup state on Home. [Manual](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2402) · [Booking insurance](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6636)

### Care intake, provider results and profile

![Provider results reference](references/provider-results.png)

**Care type.** A 354 × 44 navigation row and 354 × 6 progress rail introduce the question. An unselected option measures 354 × 110.79 for the shorter choice and 354 × 133.19 for the longer choice. Both use a 26-radius white container, 40-square lead icon, 232-wide copy column and 20-square selection mark. The height difference is driven by wrapped explanatory copy. Preserve the full-card target and explicit selection, then change the footer’s enabled state. The geometry dump shows negative and overlapping wrapper offsets in this imported frame. Use the child sizes and visible order as evidence before treating the wrapper coordinates as a spacing rule. [Unselected](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2702) · [Selected](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2752)

**Visit reason.** Routine, current concern, expanded and no-match specimens share the question and footer anatomy. In the current-concern selection the search control is 354 × 60. Three visible selected chips measure 115, 98 and 106 wide at 40 high. Choices and category groups fill or wrap to the grid. The two measured category modules are each about 354 × 147. The heading and helper layers have overlapping bounding rectangles in the imported file. Inspect rendered text before deciding how to resolve alignment. A search query, selected reasons and expansion are distinct properties. [Routine](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2802) · [Concern selected](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2950) · [Expanded](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3025) · [No matches](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3094)

**Results and provider card.** The summary search is 354 × 74 with a 24-square icon, query/location stack and trailing Edit text. Filter and Sort controls are about 85 × 48 and 89 × 48. Results use three 354 × 384.9 cards, radius 28, separated by 20. Each has a 312-wide net content area with a 70.1-high identity stack, about 18.1 each for address and insurance, a 32-high availability heading region, an 80.5-high day strip and 48-high outline action. Provider name and specialty establish identity, network verification appears on its own line, and the quiet day cells invite time selection without competing with identity. Full days are muted, while count-bearing days remain available. The results screen distinguishes “Aetna selected” from confirmed coverage. Empty results have a separate view. [Provider card](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3157) · [Empty results](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3333)

**Doctor profile.** The 354 × 267 hero is followed by 354-wide rounded panels. In the primary-care specimen the sequence is a 192-high context panel, a 627-high location/availability panel, then 226-, 285- and 148-high explanatory sections. Gaps between panels are 20. The location module’s content is 308 wide and includes the address, a 67.5-high next-availability cue, a 141.5-high date region and 106-high time grid. Separate specimens show an explanatory overlay and distant availability. Those affect the choice content and context message without replacing core profile identity. [Profile](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3370) · [Explanation](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3508) · [Distant](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3667)

### Scheduling, support, review and confirmation

![Booked confirmation reference](references/confirmation.png)

**Availability.** The 354 × 110.1 identity summary card uses radius 24. Insurance status is a separate 18.1-high line. The 354 × 157.5 date region has a 47-high heading and an 80.5-high strip. Five date cells are 64.4 × 80.5 with four 8-unit gutters. The time selection grid is 354 × 106. Three 111.33 × 48 cells, two 10 gutters, and a 10 row gap define it. Each cell uses radius 18. Selected uses lime, while the other visible time choices are white. Distant availability adds a 354 × 67.5 cue and shows a single 48-high time row. The calendar is an overlay variant. [Selected](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3831) · [Distant](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4302) · [Calendar](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4112)

**Parent support.** The screen stacks the question, support explanation and a 354 × 747 radius-28 module. Inside are a 352 × 52.5 header, 82 × 100.5 add/edit control and 352 × 138 helper panel. The long outer frame extends below the 874-high phone crop and the 354 × 108 bottom controls occupy a separate layer. The parent details overlay is 402 × 1120 with a 352-wide header and form. Within it are a 272-high contact group, 354-high preferences group and 56-high action. Missing contact is a separate error case. The invitation-ready modal is 378 × 296, radius 32, with a 44-square close, 48-square cue and 340 × 56 primary action. Parent optional, missing information and invitation ready are workflow states. [Optional](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4391) · [Details](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4441) · [Missing contact](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-3982) · [Invitation](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4620)

**Doctor note.** A 354 × 6 progress row, two-line heading, and 354 × 48 instruction block precede the 354 × 180 white composer with radius 24. The 354 × 100 bottom control region is separate from the text input. There is a 110 × 40 Ask parent action in the measured arrangement. The empty and saved screens vary the user’s input and related affordance. Preserve text through navigation in a future implementation. [Empty](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4636) · [Saved](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4679)

**Review.** This screen uses margins of 20, giving a 362-wide column. The 362 × 303.6 appointment recap uses radius 26 and 17-unit sides. The three primary blocks are 328 × 81.6 for clinician, 328 × 114 for visit data, and 328 × 58 for the lower section. Smaller review sections are 362 × 117.5 with a Forum heading and a 78-high card; the longest is 175.5. Gaps are 28. Typical content space is 266.4 wide before a 49.6 × 44 Edit action. The 402 × 97 footer visually separates confirmation from editing individual cards. [Review](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4720)

**Confirmation.** A 402 × 346 hero places a 102-square portrait slot centrally, with a 354 × 44 title and 354 × 51 supporting copy. The displayed Figma export shows a ring with a blank center in the portrait slot. The body starts with a 125 × 31 action cue, then displays date/time and duration before a 354 × 126 consultation prompt. This prompt has radius 16 and a pale yellow-green fill. A 354 × 246 radius-26 white card groups four 320 × 57 actions with 37-square circular icons. This creates a clear order from success, to appointment facts, to the preparation task, to convenience actions. [Confirmation](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-4835)

### Calculator, service rows and coverage

![Populated calculator reference](references/calculator.png)

**Calculator introduction and template selection.** The intro has a 334 × 303.94 artwork frame, with a 334-square vector and a 147.84 × 320.12 phone layer. The benefit card is 354 × 249, with 316-wide rows and 23-square checks. Progress uses 354 × 6 and Continue uses 354 × 56. Start a calculation repeats the 354 grid across a 52-high search, an 80-high fresh option, a 36-high grouping heading and a ~459–461-high previous-appointment list. The no-match specimen omits the list and keeps the fresh action. Populated setup adds the clinician estimate confirmation. Its hero is 354 × 208 and its cost preview is 354 × 252 at radius 26, with the total above the service rows. This confirms the source of the estimate before the ring becomes the primary read. [Intro](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-1965) · [Picker](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2148) · [Selected](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2018) · [No matches](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2108) · [Provider estimate](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2244)

**Estimate ring.** The white 358 × 335 card uses radius 26. A 250-square ring fills 69.83% of card width and is horizontally centered with 54 on either side. Its populated top inset is 62, leaving 23 below. Calculator / Deductible is 162 × 32 with radius 16 and a 3-unit inset. The estimate, caption and marker icons occupy the ring’s center and circumference. The empty variants retain the card and ring footprint with zero and a quiet track. The design encodes relative share of the estimate in the segmented ring. The board provides static endpoints. A future reveal should preserve the starting point and have a reduced-motion path. [Ring card](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5681) · [Empty with guidance](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5468) · [Empty alternate](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5580)

**Breakdown and additional costs.** The populated breakdown wrapper is 354 × 268 and a representative visible row is 354 × 96. The main 312 × 42 region holds the 28-square remove affordance, 34-square service icon, two-line name/provenance, right-aligned price and 18-square detail cue. The optional contribution strip shows a 96 × 10 mini track. Additional costs uses a 354 × 159 wrapper, a 312-wide divider, 34-square icons and 63 × 28 Add pills. The additional row makes the speculative qualifier subordinate and bolds the amount. Existing project direction is to reveal removal only in Edit mode. The linked populated screenshot shows remove controls while its pill still reads “edit,” so it does not establish the default state. Add should move a service into the breakdown and change the total and chart from the same data. [Breakdown](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5728) · [Additional costs](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5701)

**Lab detail.** The detail screen creates a 354-wide reading column. Heading is 354 × 40, supporting line 354 × 21, estimate card 354 × 312.8, explanatory groups about 300 and 329 high, and the collapsed “Suggested questions” card 354 × 78. The standalone cost sample at 223 × 103.94 is a scaled composition with fractional radii; the flow detail card is the relevant phone measurement. Suggested questions has an expanded screen. Use the disclosure state to control the list, while preserving the estimate and explanation above it. [Detail](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2444) · [Expanded](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-2573)

**Spending projection.** The populated card is 354 × 409, radius 26, with 19-unit sides and 316-wide contents. From the top the sections are a 32-high switch, a 77-high amount region, a 92-high infographic and 141-high ledger. The repeated vertical gap is 16. The infographic includes three soft bars measuring 100, 101 and 100 wide, each 22 high with radius 6. Their occupied width is 301 / 316, or 95.25%, with the remaining 15 distributed as gaps. Bars represent phases visually. The near-equal phase widths cannot be read as a literal dollar scale. A projection makes the new spend separate: $300 already spent + ~$113 = ~$413. No-contribution specimens are shorter, such as 354 × 241 in standalone deductible. Switches labeled Calculator / Deductible and Family / Individual represent different interactions even when the shell looks similar. [Projection](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5794) · [Scope switch](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5843) · [No projection](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5936)

**Home coverage card and detailed education.** Compact coverage cards are 354 wide with a white 349-high main card in the before-deductible and individual coinsurance specimens, radius 26, with a note below. Width is preserved in the family version, whose main card is 348 high. The heading/scope control is 318 × 32, threshold area 318 × 34, phase track 318 × 6, explanation 316 × 48 and action 129 × 40. Contrast the 6-high status track with the 22-high projection bars. The detailed education view uses a 354-wide phase section, with a 316 × 100 journey graphic and 316-wide explanatory stack. A related insurer guidance card includes what to ask and contact options. Phase and amount are state, scope is a selector, and annotations explain verification. [Before deductible](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6110) · [Individual coinsurance](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6048) · [Family coinsurance](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6079) · [Education](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-5397) · [Insurer guidance](https://www.figma.com/design/JR2FJMk3Leb4th1NhWAq4v/Untitled?node-id=1-6025)

## 4. Issues to resolve before treating the board as a specification

| Priority | Finding | Design decision needed |
|---|---|---|
| High | Calculator ring is ~$113 and its accessible label describes $100 + $13. The corresponding edited rows display $100 + $13 + $13 = $126 with percentages 73% + 9% + 9% = 91%. | Choose active services. Derive the headline, rows, percentages and projection from one list. For the two ring services, the exact shares are 88.50% and 11.50%. |
| High | The fully covered Home specimen displays $6,500 and says the $10,000 out-of-pocket maximum is met. Both coinsurance cards correctly place $6,500 between $5,000 and $10,000. | Tie the phase label, payment explanation and bar to the same threshold and scope. |
| High | The $300 before-deductible example says “Split With Insurance” while its explanation says the member pays until $5,000. | Align the phase pill with the threshold and body. |
| High | Lime X on the quiet close surface measures approximately 1.60:1. Muted navigation gray `#929694` on white is 2.99:1. Lavender `#A38AD7` on white is 2.93:1. | Give essential glyphs and selected states sufficient contrast against their actual backgrounds. Keep text labels and state cues together, particularly for progress. These are targeted solid-color spot checks. |
| Medium | There are two distinct segments labeled for deductible: view switching and insurance scope. Their selected order is inconsistent between specimens. | Specify selection order and labels independently. Keep the contrast treatment recognizable. |
| Medium | The ring, option grids, card text and illustrations include authored offsets, clipped wrappers and hidden reused layers. Some presentation names do not match their visible contents. | Use actual component bounds and product screenshots for measurements. Verify long text and safe area in the target UI before fixing heights. |
| Medium | The source repeats specimen and demo copy, and several logos and portraits are empty. The confirmation screen includes prototype copy. | Decide product copy and imagery before production. Preserve asset slots and measured geometry. |
| Verified | The isolated pending task reads “Not started” and “To do.” The isolated completed task reads “Completed” and “Done.” | Use this pair as the status reference when reviewing other Home duplicates. |

The basic palette works well when dark text is used on light paper. Ink `#1C2920` on the warm surface is approximately 13.87:1 and on lime is 11.78:1. Supporting ink `#374439` on white is 10.25:1, and the field label `#58705B` on white is 5.41:1. These results are pair-specific and do not cover every gradient position, font size or composite surface.

## 5. Reuse rules and measurement appendices

- Shared foundations should carry palette references, semantic colors, typography roles, radii, spacing and effects. Keep the resolved source mapping alongside any future code names.
- Shared controls include the pill CTA, outline action, icon button, search field, two-position selector, selection chip, status pill, progress segment and day/time tile. Keep optional labels, disabled states and selected states explicit.
- Shared cards include the clinician stack, appointment preparation card, task row, coverage summary, provider result, cost row and estimate. Separate slots for progress, guidance and footer actions let each card accommodate real content while retaining the source proportions.
- Screens combine those cards and controls through the 354-wide grid or their documented exception width. The screen owns navigation, safe area, scrolling, footer and overlay placement. A preview can add mock status chrome for comparison with Figma.

| Appendix | What to look up |
|---|---|
| [Layer measurements](layer-measurements.csv) | All 5,982 nodes reported within the section. Includes parent, coordinates, width, height, aspect ratio, share of parent and Figma link. Coordinates are local to the parent; clipping and visual overlaps can alter what is visible. |
| [Module properties](module-properties.json) | 167 targeted nodes inspected for fills, strokes, radii, effects, clipping and exposed auto-layout. The observed zero padding on some imported wrapper layers differs from their child offsets. |
| [Typography inventory](typography-inventory.csv) | 121 distinct run signatures returned, including examples, weight, unit, line height and tracking. The extract includes working-board and instance text, so counts measure occurrences, not the number of product roles. |
| [Resolved Figma definitions](figma-variable-definitions.csv) | 73 definitions exposed for the linked section, with source names retained. |
| [Brand gradient](brand-gradient.json) | Position, RGB, opacity and transform for the hero vector layers and confirmation equivalent. |
| [Visual references](references/) | Board overview and six Figma renders used to cross-check visual layout and states. |
