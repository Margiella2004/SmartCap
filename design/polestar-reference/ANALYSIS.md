# Polestar app: layout and design analysis

Captured from Mobbin on December 10, 2026 (21 screens, low-res previews, in this
folder). Used as a pattern reference only: no Polestar name, logo, typeface or
artwork goes into SmartCap.

## Screens captured

| File | Screen | Mobbin |
|---|---|---|
| 01 | Home: status block + 2 × 2 tiles | supplied by the user |
| 02, 03 | Exterior control (dark, light) | [link](https://mobbin.com/screens/fc1ae5b4-4bf3-4c17-b033-a6a3fd07f29e) · [link](https://mobbin.com/screens/f9be9f30-dfe2-43a9-ad14-bd0caefc9a84) |
| 04 | Charge control (light) | [link](https://mobbin.com/screens/fbcf0b2e-ad96-43c4-ae45-6756da69bc33) |
| 05 | Tile action settings sheet | [link](https://mobbin.com/screens/f9c7a6d0-656e-4775-b82f-4080ef778ed9) |
| 06 | Cars tab list | [link](https://mobbin.com/screens/f209471c-0dba-4e74-a11d-6464097bcdc5) |
| 07, 09 | Climate (running, off) | [link](https://mobbin.com/screens/e6d537df-422d-44de-9174-322b0e7d386a) · [link](https://mobbin.com/screens/c6f9d3d6-6a63-4c28-90de-5ee2b5245db1) |
| 08 | Statistics rows | [link](https://mobbin.com/screens/dfaa06c6-d952-4b18-949d-2386cfc182dc) |
| 10, 11, 12 | Help sheets | [link](https://mobbin.com/screens/ddc8c5cf-c251-4c4b-a859-c8f703c949dc) · [link](https://mobbin.com/screens/d2be418b-aa56-4041-9b93-c1d802f6cc8d) · [link](https://mobbin.com/screens/ce6ec891-8bf7-4bba-9c87-557d07ff9ef9) |
| 13 | Create account form | [link](https://mobbin.com/screens/f0a529e1-afb6-44eb-8ee0-0a5e68122e9d) |
| 14 | Push permission | [link](https://mobbin.com/screens/e68a327e-1320-4f7c-b6ee-1ebe4b3287ca) |
| 15 | Car name field | [link](https://mobbin.com/screens/df162b17-014e-418b-95b4-ca1e9b5d843b) |
| 16, 17 | Pairing progress and complete | [link](https://mobbin.com/screens/db674bad-5b09-441f-b9f2-24aa2f12d515) · [link](https://mobbin.com/screens/d8949816-d17d-4bdd-b1a2-e7370fa40355) |
| 18 | Profile menu | [link](https://mobbin.com/screens/b411f2da-ce57-4167-b950-b23e54212220) |
| 19, 20 | App settings (dark, light) | [link](https://mobbin.com/screens/65980827-3d55-4fb5-83a9-dbe535d7671b) · [link](https://mobbin.com/screens/1cbab389-f1c4-4793-ad1b-feb288537af1) |
| 21 | Account | [link](https://mobbin.com/screens/09800c64-e1c2-4789-806f-977e1163acef) |

## Layout

- **Home (01):** the top 40% is status: two big figures ("33%", "65 mi"), a
  two-tone bar, then a small grey name over a white state line. The bottom 60%
  is a 2 × 2 grid of square tiles that runs almost edge to edge with a 4 pt gap.
- **Tile anatomy:** label top-left, value directly under it, "···" top-right,
  one line icon bottom-left. Nothing is centred. A tile is filled orange when
  it is active or needs attention, dark grey otherwise.
- **Control screens (02–04, 07):** an orange back arrow and a small grey centred
  title; a large square image panel; a two-line status (state in ink, detail in
  grey); then one full-width action bar pinned above the tab bar.
- **Lists (06, 08, 18–20):** 18 pt side margins; rows about 40 pt tall; label
  left, value right in grey, a small orange arrow at the far right; a hairline
  under every row. Section labels are small and grey, with space above.
- **Sheets (05, 09–12):** a grabber, a small grey centred title, ✕ top-right,
  then left-aligned text and rows. Same rows as everywhere else.
- **Onboarding (14, 16, 17):** an image panel on top, a large left-aligned
  sentence, small body text, then the action bar at the bottom. Steps show as
  "4/4" in grey beside the headline.

## Shape, depth, colour

- **Corners:** zero everywhere. The only round things are round by nature:
  toggle knobs, radio buttons, icon buttons, the spinner.
- **Depth:** no shadows and no gradients on surfaces. Separation is surface
  colour and 1 px hairlines.
- **Light theme:** white page, light grey panels (about #EBEBEB), black ink,
  grey secondary ink (about #6E6E6E), orange accent (about #FF7500).
- **Accent use:** arrows, the selected tab, an "on" toggle, a selected radio,
  and a tile that needs you. Never decoration, never body text.
- **Primary action:** a full-width rectangle, about 60 pt tall, in the inverse
  colour (black on light, white on dark), label bottom-left, an arrow or
  chevron on the right. The secondary action is a plain text link with an arrow.

## Type

- One sans-serif family, one weight (regular). Hierarchy is size and colour
  only: about 40 for the big figures, 20–24 for headlines, 15–16 for rows,
  12–13 for captions.
- A grey line directly above or below a black line is the standard pair
  ("Locked" / "Doors closed"; "Polestar 2" / "Ready to use").
- Everything is left-aligned except small navigation titles.

## Components to copy

| Component | Rule |
|---|---|
| Tile | Square, label + value top-left, ··· top-right, icon bottom-left, orange when it needs you |
| Row | Label, grey value, orange arrow, hairline |
| Action bar | Full-width ink rectangle, label left, arrow right |
| Text link | Label + orange arrow |
| Toggle | Orange when on |
| Radio row | Label left, radio right, hairline |
| Stepper row | − value + across the full width |
| Field | Grey filled rectangle with an ink underline, label above |
| Tab bar | Five line icons, no labels, selected is orange |
| Toast | Grey bar with ✕ above the tab bar |

## Rules for SmartCap

1. Radius 0. Circles only for things that are round by nature.
2. No shadows, no gradients.
3. White page, grey panels, black ink, one orange accent.
4. Orange means "needs you" or "selected". Nothing else is orange.
5. One typeface (Inter), regular weight; size and grey do the hierarchy.
6. Left-align. Label over value. Grey over black.
7. Primary action is a full-width ink bar at the bottom, label left, arrow right.
8. Lists are rows with a value and an orange arrow, with hairlines.
9. Home is a status block over a 2 × 2 tile grid. The tab bar is icons only.
10. Missed is grey, never red.
