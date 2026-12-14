# SmartCap build plan (agreed 2026-12-13)

Every screen uses the SmartCap design system: `BrandColor`, `BrandType`, `DS.*`, `BrandSpace`, and `ArtSlot`/`ArtPanel` for any art. Each Mobbin reference is for layout and behaviour only; none of their look is copied. The links are in `refill-references.md`.

Rules that still apply:
- No third-party dependencies.
- No drawn illustrations.
- Skip goes at the top right.
- Test mode never calls or texts anyone.
- Medical and crisis copy goes in files marked for clinician or pharmacist review.
- No medication or pharmacy name on the lock screen.

## Totals
- 4 shared components
- 28 screens and sheets
- The Supply screen has 9 states; the trusted-contact Settings card has 2.

## Phase 0: Shared components (4)
| Component | Used by | Reference |
|---|---|---|
| Bottom sheet over a dimmed screen | Every refill and trusted-contact sheet | Snoonu, Target |
| ⓘ info popover (own 44 pt tap area, opens below the term) | "Auto refill", "Refills left" | Quizlet, Zocdoc |
| Rivian-style Home tile with a round button | Home | Rivian |
| Settings card with a toggle and a greyed-out state | Trusted contact | Our Personalization card |

## Phase 1: Home (1 screen + 1 banner)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 1 | Home | 4 tiles: Supply, Check-in, Nudge ▶ (rings the cap), Location (Find your bottle). The Bottle tile is removed. Tapping the bottle picture opens the dose; the battery chip opens the controls. | Rivian |
| 2 | Set-up-refills banner | An icon, one line, "Set up", and ✕. Shown once, 2–3 days after onboarding. | Best Buy tip card |

## Phase 2: Label scan (3)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 3 | Scan your pill bottle (intro) | A big bottle ArtSlot, 3 tips, a filled **Scan label** button (this asks for the camera), and a plain **I'll type it in** | Grab, Apple Health |
| 4 | Scanning | A heading and subtitle, a rounded camera panel with a label-shaped outline, a hint line, "Or", then **Type it in** and **Use a photo** rows | Klarna, Apple Health frame |
| 5 | Result sheet | The medication name and strength, with **This is it** / **Scan again**. If nothing is found: **Type it in** / **Try again**. | Target, Apple Health "No Results" |

## Phase 3: Refill setup in onboarding (5)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 6 | How do you get your refills? | 3 cards: Auto refill ⓘ, I order myself, Not sure. Skip at the top right. | Tonal, LinkedIn |
| 7 | Auto refill explainer (sheet) | **How it works** (3 icons), **Good to know** (the 3 limits), then Set it up / I'll do it later, or **Got it** when opened from the ⓘ | Saily |
| 8 | Find your pharmacy (sheet) | An address/ZIP search field, a **Use my current location** link (this asks for location), and address suggestions | Airbnb, Redfin |
| 9 | Pharmacy results | A map with your location dot, then a list: name, address, open until, distance, and the "Connects with SmartCap" tag on Walgreens | GoodRx |
| 10 | Pharmacy details (sheet) | Name, address, distance, phone, hours, a mini map, and **This is my pharmacy** | Chime |

## Phase 4: Supply and refill sheets (8)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 11 | Supply screen | Pills left and days left, a text status line (no progress bar), the pharmacy row (Call, Directions), refills left ⓘ, the refill method, and Recount. 9 states: Good, Not set up, Order now, Order today, Ordered, Should be ready, Pick up by, Delayed, Out. Plus a "Needs renewal" tag. | Hers refill tile |
| 12 | Review your refill (fake Walgreens page) | The texts toggle, the prescription, pick-up location, pickup time, pay at the pharmacy, fine print, Back / Confirm refill, and Need help? Call | GoodRx confirm |
| 13 | Order confirmed (sheet) | "Refill ordered ✓", usually ready in 1–2 days, "Walgreens will text you" | Snoonu, Shipt |
| 14 | Walgreens error (sheet) | "Walgreens couldn't do it", with Call / Try again | Blue Bottle, Zomato |
| 15 | Did you pick it up? (sheet) | Picked it up / Not yet / It's delayed | Dott |
| 16 | Got my refill (sheet) | Pills in the new bottle (a stepper, with "Last time: 30" as the hint), plus refills left the first time | eBay quantity, GetYourGuide |
| 17 | It's delayed (sheet) | A reassuring line, the usual causes, Call, and "We'll check tomorrow" | Careem, Keeta |
| 18 | Last refill (sheet) | "Ask your doctor to renew it now", with Remind me later / I've asked. Reminders at 14 and 7 days left. | Our own |

## Phase 5: Trusted contact (8)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 19 | Level 1: missed dose (sheet) | "You missed yesterday's dose", with I did take it / OK | Our own (copy needs clinician review) |
| 20 | Level 2: offer (sheet) | "Two missed in a row", then "Would it help to have someone check in?", with Choose someone / Not now (Don't ask again after the second time) | Our own |
| 21 | How it works | The 3 steps, then Continue. Followed by the native contact picker. | Cash App rows |
| 22 | What they'll get | A preview of the one text, then Send invite, which opens the native Messages composer | Our own |
| 23 | Waiting for / [Name] said yes | One screen with 2 states | Our own |
| 24 | [Name] hasn't said yes (sheet) | After 3 days: Remind them / Choose someone else | Our own |
| 25 | Level 2: warning (sheet) | "We'll check in with Sam at 2 pm", with I took it / I'm OK, don't tell them. The cap rings. Swiping it away doesn't cancel. | Our own |
| 26 | Level 3: sent (sheet) | "We let Sam know", with Message Sam | Our own |

## Phase 6: Settings (2)
| # | Screen | Contains | Reference |
|---|---|---|---|
| 27 | Settings tab | Adds the trusted-contact card (the Personalization style with a toggle; greyed out when off), shown only after setup | Our Personalization card |
| 28 | Refills page | Change the method, change the pharmacy, refills left, and reminders on or off | Our settings rows |

## What gets removed
- The Bottle tile.
- The day-3 "Someone for hard days?" Home card.
- The old trusted-contact entry in Settings.
- The volume control on the Nudge tile, which moves to its settings.

## Onboarding after this
Welcome → Scan intro → Scanning (with the result sheet) → Type* → Strength* → Review → Refills → Pharmacy → Routine → Add cap → Screw on → Tutorial.
That is **12 screens**, or **10 when the label fills in the type and strength**.

## Not in this plan yet
- Find my bottle redesign (flow 3). The Location tile opens the current screen for now.
- The cap alert, its rules and the backup time (flow 4).

## How each phase is checked
- A debug-menu jump for every state, like the existing `-jumpTo`.
- Fake pharmacy, Walgreens and invite services.
- Build and look at it on the iPhone 13 mini.
- Run the full test suite.
- Commit only when asked.
