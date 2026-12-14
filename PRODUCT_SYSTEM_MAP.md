# SmartCap: complete product system map

> **Suggested prompt for visualising:** "Turn this into a visual system map of the
> app: one node per screen, grouped by tab, with each screen's buttons and
> controls listed inside it, and arrows for the navigation and flows. Colour
> nodes by status (New, Change, Reuse)."

**Product:** an iPhone app plus a smart pill bottle for someone starting an SSRI
for depression. The bottle **senses** when it's opened, how many tablets are
left and when the dose was taken. You never operate it to take a dose. The app
records doses automatically, nudges gently, helps you find the bottle, and
tracks mood and symptoms in a weekly recap dashboard.

**Look (restyled December 10, 2026):** flat and modernist, modelled on the
Polestar app's patterns: white page, grey square tiles, near-black ink, one
orange accent for "needs you", no rounding, no shadows, one sans-serif.
Built so far in this look: Home (status block + four tiles), the icon tab bar,
Settings (Profile, Alarm, Light, Your space), and every existing screen restyled.
See `POLESTAR_RESTYLE_PROMPT.md` for the checklist.

**Status tags:** `New` = to build · `Change` = exists, rework · `Reuse` = exists, keep · `Remove` = scrap

**Principles:** no guilt and no streaks · safety one tap away · discreet by
default · sound is opt-in · nothing leaves the phone unless you share it ·
test mode (no real calls or texts to 988, 741741, 911) stays on in the prototype.

---

## 1. Top-level map

```text
Onboarding
  └─> App
       ├─ Today tab (Home, Polestar style)
       │    ├─ Week calendar ──> day in Journal
       │    ├─ Battery tag ──> Control screen (device section)
       │    ├─ Bottle tile
       │    │    ├─ not taken ──> "Not taken yet" ──> I took it ──> Confirmation
       │    │    ├─ due / opened ──> Live dose screen
       │    │    ├─ taken ──> Confirmation (today's record)
       │    │    └─ ··· ──> Control screen
       │    ├─ Check-in tile ──> Check-in
       │    ├─ Nudge tile (tap plays sound; hold and drag sets volume) ··· ──> Alarm settings
       │    ├─ Location tile ──> Find my bottle (Location screen)
       │    ├─ Live dose screen  (from Live Activity / notification)
       │    ├─ "Did you take it?" prompt
       │    └─ Confirmation ──> Log how you feel (Check-in) · Back home
       ├─ Journal tab (weekly recap dashboard)
       │    ├─ No check-in today? ──> Check-in pops up first ──> dashboard
       │    ├─ Summary + mood line (this week vs previous) · ‹ week › (weeks only)
       │    ├─ Day list ──> Day timeline (edit) · + Add check-in
       │    └─ ··· ──> Share with prescriber
       ├─ Help tab ("Need help now?")
       └─ Settings tab
            ├─ 1. Profile (name, medication, dose window, privacy, data)
            ├─ 2. Alarm (Smart nudge, sound, volume, quiet hours, home and away)
            ├─ 3. Light (glow, colour, brightness, pattern)
            ├─ 4. Your space (rescan a room; new space hinted)
            └─ Later: Trusted contact
Always available: "Need help now?" (its own tab, plus in Check-in)
Outside the app: Lock-screen Live Activity · Notifications · The bottle (light, sound)
```

---

## 2. Core flow: taking a dose

```text
Dose window opens (from Reminders)
  └─> Live Activity on the lock screen: "Due now"
       └─ (optional) tap ──> Live dose screen
  └─> Bottle senses: cap opened + tablet count drops
       ├─ count dropped ──> Taken ──> Confirmation ──> (Log how you feel) Check-in ──> Journal dashboard
       ├─ opened, count same ──> "Did you take it?" ── Yes ──> Confirmation
       │                                            └─ No ──> nothing recorded
       ├─ bottle missed it (backup): Bottle tile ──> "Not taken yet" ──> I took it ──> Confirmation ──> done
       └─ never detected before window closes ──> Missed (neutral wording, next step)
Side paths: Ring bottle (find it) · Smart nudge if you walk past it
```

---

## 3. Lock screen and notifications

### Live Activity · `Change`
| Element | What it does |
|---|---|
| Status line | "Due now" → "Opened" → "Taken 8:12 · 27 left" |
| 3-node progress line | Due · Opened · Taken |
| Remind later | Mutes the nudge for this dose |
| Tap | Opens the Live dose screen |
| Removed | Ring now, Pause (`Remove`) |

### Notifications · `Change` / `New`
| Notification | When |
|---|---|
| "Your daily moment" (discreet) or "Time for your sertraline" (clear) | Window opens |
| "You just passed your medication" + vibration | Smart nudge, second pass |
| "Your dose is waiting at home" | You're away during the window (once) |
| "Welcome back, your dose is still open" | You arrive home, window still open |
| Last call | 15 min before the window closes |
| Every notification | "Fewer reminders" action |

---

## 4. Today tab

### Home (Polestar style) · `Change`

```text
 M  T  W  T  F  S  S                  ← week calendar
 ✓  ✓  ✓  ●
 Taken 8:12                 ╭───╮
 27 left                    │   │ ▮ 82%   ← small battery tag on the illustration
 ▬▬▬▬▬▬▬▬░░                  ╰───╯
 Sertraline 50 mg                    ← small
┌──────────────┐┌──────────────┐
│ Bottle    ···││ Check-in  ···│     ← 2×2 tiles, shorter than Polestar's
│ Taken      ◉ ││ Not yet    ☺ │
├──────────────┤├──────────────┤
│ Nudge     ···││ Location  ···│
│ Gentle     ♪ ││ Kitchen    ↗ │
└──────────────┘└──────────────┘
   ▦      ☰      ?      ⚙            ← icon tab bar: Today, Journal, Help, Settings
```

| Element | What it does |
|---|---|
| Week calendar (top) | Seven days; check under taken days, face under check-in days. Tap a day → that day in Journal |
| Headline | "Taken 8:12" / "Due until 10:00" / "Missed", with "27 left" and a tablet bar |
| Medication name | Small: "Sertraline 50 mg" |
| Bottle illustration | Top right; changes with state |
| Battery tag (small) | Icon + "82%". Orange "Charge soon" under 20%; "Not connected" when offline. Tap → Control screen, device section |
| **Orange tiles** | Mean "needs you" (dose due, check-in not done). No orange = done for today |
| Tab bar | Icons: Today · Journal · Help · Settings |
| Not on Home (for now) | Treatment week and "starting" label. The beginner versus ongoing state is deferred |

#### Bottle tile · `New`
| State | Tile shows | Colour | Tap goes to |
|---|---|---|---|
| Upcoming | "Next at 8:00" | Grey | "Not taken yet" |
| Due | "Due until 10:00" | **Orange** | Live dose screen |
| Opened | "Opened…" (soft pulse) | Orange | Live dose screen |
| Unclear | "Did you take it?" | Orange | Yes / No prompt |
| Taken | "Taken 8:12" ✓ | Grey | Confirmation (today's record) |
| Missed | "Missed today" | Grey (never red) | "Not taken yet" (with missed wording) |
| Not connected | "Bottle not connected" | Grey | "Not taken yet" (manual confirm) |

"···" menu: Find · Light on/off · Bottle settings (→ Control screen).

#### Check-in tile · `New`
| State | Tile shows | Tap |
|---|---|---|
| Not done | "Not yet" (orange after a dose) | Check-in |
| Done | Today's mood face | Check-in (edit) |

"···" menu: Low-energy check-in.

#### Nudge tile · `New`
| Gesture | What it does |
|---|---|
| Tap | Plays the nudge sound on the bottle |
| Hold while it plays, drag up or down | Sets the volume; a vertical level fills inside the tile; let go to save |
| Status line | Off / Gentle / Full |

"···" menu: Quiet for today · Alarm settings.

#### Location tile · `New`
| Element | What it does |
|---|---|
| Status line | "Kitchen counter" (or "May have moved") |
| Tap | Find my bottle (Location screen) |

"···" menu: Ring.

### "Not taken yet" (backup when the bottle missed it) · `New`
| Element | What it does |
|---|---|
| Bottle illustration | Open cap, no check |
| Headline | "Not taken yet" (or "Missed today", neutral) |
| Detail | "Your window is 8:00–10:00" |
| **I took it** (primary) | Records the dose → Confirmation plays → done |
| Ring bottle | Can't find it |
| Not yet | Back to Home |
| If you miss a dose (link) | Next-step info (pharmacist review) |

Reuse: `DoseStore.markTaken` with source "manual".

### Live dose screen (Uber-style) · `New`
| Element | What it does |
|---|---|
| Bottle image (top half) | Glows while due; closes with a check when taken |
| Status sheet | Status line + 3-node line |
| Ring | Find sound + flash |
| Close | Back to Home (the dose still records itself) |

### Control screen (Polestar / Tesla / Rivian style) · `New`
| Element | What it does |
|---|---|
| Back | → Home |
| Bottle illustration (large) | Changes with state: due, taken, missed |
| Status word | "Due" / "Taken" / "Missed" + "27 left · taken 8:12" |
| **Find** (big round button) | Rings and flashes the bottle |
| **Light** (big round button) | Tap: on/off · Long-press: colour, brightness, pattern (pulse, breathe, steady, off) |
| **Sound** (big round button) | Tap: Smart nudge on/off · Long-press: Alarm settings |
| Where is it (row) | "Kitchen counter" → Location screen |
| Quiet for today (toggle) | Silences light and sound until tomorrow |
| Battery · Connected | Status only |
| Tablets (row) | Recount, refill |
| Device (row) | Name, firmware, remove bottle |
| Removed | Lock / unlock, dose time (`Remove`) |

### Location screen (AllTrails style) · `New`
| Element | What it does |
|---|---|
| Back | → Control screen |
| Isometric 3D home | Your scanned home, soft white blocks, orange accent |
| You marker | Arrow with facing cone; turns with compass, moves as you walk (game-map feel, no AR) |
| Dotted path | Through doorways to the bottle |
| Bottle marker | Pulses faster as you get closer |
| Compass button | North-up or face-up |
| Re-centre button | Back on you |
| View button | Isometric or flat top-down |
| Bottom modal, collapsed | "6 m │ Kitchen counter" + ^ |
| Bottom modal, expanded | Ring · It's not here (drag marker / pick room) · Last seen 8:12 AM · Usual spot vs now + "Make this its spot" |
| Arrived | Modal becomes "Right here" |
| No scan | Room + surface as text, plus Ring |

### "Did you take it?" · `New`
| Element | What it does |
|---|---|
| Yes | Records dose → Confirmation |
| No, just checking | Nothing recorded |

### Confirmation (after the dose, detected or confirmed by hand) · `New` (adapts the existing dose module's "taken" card)
| Element | What it does |
|---|---|
| Bottle illustration | Cap closed, check |
| Status word | "Taken" · "8:12 AM · 27 left" (count ticks down) |
| Log how you feel (primary) | → Check-in |
| Back home | → Home |
| That wasn't a dose (link) | Undoes the record |
| After check-in | "Saved to your timeline" |

The check-in no longer opens by itself after a dose; the person chooses here.

### Check-in: one screen · `Change` (replaces today's two-step sheet)

**Entries:** Confirmation → "Log how you feel" · Home → Check-in tile (any time) ·
Journal → add or edit a past day · Live Activity after taken → "How are you feeling?"

```text
 ✕                         Need help?
 How are you feeling?
            ( morphing face )
   ●──────────────○──────────●
   Low                        Good
 Anything you've noticed?   (optional)
 [Nausea] [Headache] [Trouble sleeping]
 [Drowsy] [Jittery/anxious] [Stomach upset]
 [Low appetite] [+ Other]
 + Add a note
 [            Save            ]
```

| Element | What it does |
|---|---|
| ✕ | Close without saving |
| Need help? | → Help tab content |
| Morphing face | Changes as the slider moves |
| Mood slider (only required answer) | Not preselected; Save works once it's moved |
| Symptom chips (optional) | Tap 1 = mild (orange outline + "mild"), tap 2 = strong (orange fill + "strong"), tap 3 = clear. Starting-SSRI set, `// needs clinician review` |
| + Other | Add your own symptom word |
| + Add a note | Collapsed until tapped |
| Save | Saves and returns to Home (Check-in tile shows today's face). Very low mood → matching support ending first |
| Low-energy mode | Same screen, chips and note hidden: slider, then Save |
| Fits | iPhone 13 mini with no scrolling |

Removed from today's version: the second step, separate severity sliders, extra mood sliders.

---

## 5. Help tab · `Change`
| Element | What it does |
|---|---|
| Call 988 / Text 741741 | Test mode shows what would happen; no real call or text |
| Local hotlines | Numbers shown even offline |
| Safety plan | Your own plan |
| Grounding | Short exercise |
| Trusted contact | Call or text them yourself (never automatic) |

Reuse: `SupportScreen`, `TestMode`.

## 5b. Journal tab: weekly recap dashboard (stoic. Trends style) · `New`

**Opening it:** if today has no check-in, the one-screen Check-in pops up first.
Save or ✕ lands on the dashboard. If today is done, the dashboard shows straight away.

```text
          steady mood.
   (face) 3.8 average mood this week
          Nausea is easing · 6 of 7 doses
 ───────────────╮
               ╰──────────────  · · · Average
 ═══════════════════════════      ← previous week (grey)
   S   M   T   W   T   F   S
     ● This week   ● Previous week

 THIS WEEK
 Mon 8   (face) Okay     ✓ 8:12   Nausea · mild      →
 Tue 9   (face) Low      ✓ 8:40   Nausea, Headache   →
 Wed 10  (face) Okay     ○ Missed                    →
 Thu 11  + Add check-in  ✓ 8:05                      →
 ...
        ┌──────────────────────┐
        │ ‹  Dec 8 – 14       › │  ← floating week stepper
        │     This week         │
        └──────────────────────┘
   ▦ Today   ☰ Journal   ? Help   ⚙ Settings
```

| Element | What it does |
|---|---|
| Headline word | One plain word for the week ("steady", "mixed", "lighter"); never "bad". `// needs clinician review` |
| Summary lines | Average mood, top symptom trend ("Nausea is easing"), doses "6 of 7" (neutral, no streaks) |
| Mood line | This week (orange) over previous week (grey) and the average line; today's letter is bold |
| Day list | One row per day: mood face + word, dose ✓ time or ○ Missed (grey), symptom chips |
| Tap a day | → Day timeline (dose and check-in entries; edit) |
| + Add check-in | Fills a missed day (last 7 days) |
| Week stepper | ‹ › moves week by week; floats above the tab bar |
| Fewer than 3 check-ins | Gentle empty state: "A few more check-ins and your week will take shape." No chart |
| Share with prescriber | In the ··· menu: PDF, choose weeks |
| Reassurance line | Early side effects often ease in a few weeks. `// needs clinician review` |

### Day timeline · `Change`
| Element | What it does |
|---|---|
| Dose entry | "Taken 8:12 · detected by your bottle" or "Missed" (neutral) |
| Check-in entry | Mood + symptoms; tap to edit |
| Add check-in | If the day has none |
| ‹ › | Swipe between days |

---

## 6. Settings tab (Polestar style)

Anything already on Home (find, location, tablets, battery) is **not** repeated here.
Rows show label, current value and an orange →. Option pages use radios with a
one-sentence explanation each, then Save (Starlink style), so nothing has to be
guessed on a low-energy day.

```text
 Settings
 ┌───────────────────────────────────┐
 │ (avatar)  Your name               │  1. Profile
 │ Sertraline 50 mg · 8:00–10:00 AM →│
 └───────────────────────────────────┘
 Alarm              Gentle nudge     →   2. Alarm
 Light              Glows when due   →   3. Light
 Your space         Apartment · 4 rooms → 4. Your space (hinted)
 Privacy policy ↗   Version 1.0
```

### 1. Profile (first, most important) · `New`
| Setting | Control | Default |
|---|---|---|
| Name | Edit | From onboarding |
| Medication and strength | Edit | From onboarding |
| Dose changed | Date + new strength | — |
| Dose window | Morning / night, from the anchor activity | From onboarding |
| Change when I take it | Anchor time question | — |
| Face ID / passcode | Toggle | Off |
| Medication name on lock screen | Toggle | **Off** |
| Notification wording | Discreet / Clear | **Discreet** |
| Mood on lock screen | Never (not a setting) | Never |
| Download my data | Row | — |
| Delete all my data | Row → clear warning | — |
| Where data lives | "On this phone. Nothing leaves it unless you share it." | — |

### 2. Alarm (Smart Alarm + Tide Guide style) · `New`
| Setting | Control | Default |
|---|---|---|
| Smart nudge | Off / Gentle / Full (radio + one sentence each) | **Off** (opt-in) |
| Sound | Tone list with ▶ preview | Soft chime |
| Volume | Slider (also set by holding the Nudge tile on Home) | Medium |
| If you walk past again: louder sound | Toggle | On |
| If you walk past again: vibrate phone | Toggle | On |
| Quiet hours | Time range | 10 PM – 7 AM |
| Remind me when I get home | Toggle | On |
| Only sound when I'm nearby | Locked on | On |

**Nudge ladder**
1. Window opens → bottle light glows + notification.
2. Walk past without taking it → soft chime, once.
3. Walk past again or 15 min later → louder sound + phone vibrates + "You just passed your medication".
4. Last call → time-sensitive alert.
5. Dose detected → everything stops.

**Distance rules**
| Phone is… | Bottle | Phone |
|---|---|---|
| Next to it | Nudge plays | Vibrates on second pass |
| Home, other room | Light only | Quiet notification |
| Away | Silent | "Your dose is waiting at home" once |
| Back home | Light glows | "Welcome back, your dose is still open" |

**Never sounds:** quiet hours · after the dose · phone away or out of range.
**Find sound:** separate, on demand, always plays (even in quiet hours).

### 3. Light · `Change` (reuses the existing Light page)
| Setting | Control | Default |
|---|---|---|
| Glow when due | Toggle | On |
| Colour | Swatches | Brand orange |
| Brightness | Slider | Medium |
| Pattern | Pulse / Breathe / Steady (radio + one sentence each) | Breathe |

### 4. Your space (hinted only) · `New`
| Element | What it does |
|---|---|
| Your home | Thumbnail of the scanned model, "Apartment · 4 rooms" |
| Rescan a room | Opens the scanner for one room |
| Scan a new space | For travel or moving; shown as a hint ("Coming soon"), no flow designed |

### Footer
Privacy policy ↗ · Accessibility ↗ · Version. Test mode and the state controller stay in debug builds only.

### Later (not in this pass)
- **Trusted contact** and what they can see (Nothing / Missed 2+ days / Weekly summary): the "cherry on top" feature.
- Check-in options (when to ask, low-energy mode, take a break), reminders cap, pause reminders, travel time zone, safety plan, prescriber details.

---

## 7. Onboarding

| Step | Status |
|---|---|
| Welcome | Reuse |
| Add medication (type or scan label) → type → strength → schedule (morning/night) → start date → tablets → review | Reuse |
| Reason → space type → routine → place your dose → anchor time | Reuse |
| Pair your bottle (press, connect, connected) | Reuse |
| Screw-on + cap tutorial | Remove or shorten to one screen |
| "Want a gentle sound when you pass your bottle?" (Not now = default) | New |
| Trusted contact | Reuse |
| Scan your home (LiDAR/AR) or skip | Reuse (scanner interactions still to be walked through) |

---

## 8. States the app must handle

| State | Response |
|---|---|
| Several low-mood days | Offer low-energy mode once; make "Need help now?" clearer; never alert anyone automatically |
| Missed doses | Neutral wording, "If you miss a dose" link, no streak loss |
| Days without opening the app | No backlog; "Welcome back" |
| Dose change | Restart the starting phase; ask whether to reset symptoms |
| Wants to stop medication | Prescriber info; no tapering advice |
| Shared home | Discreet wording, sound off, medication name hidden |
| Travelling / away | Pause reminders, time zone choice, bottle silent |
| Overwhelmed by notifications | Daily cap, "fewer reminders" from any notification |
| Bottle opened, no tablet taken | "Did you take it?" |
| Someone else opened the bottle | "That wasn't a dose" undo |
| Bottle moved | "It may have moved. Last seen…" |
| Bottle low battery / not responding | Status on Control screen + one notification |
| Crisis | Help one tap from every main screen; numbers shown offline |

---

## 9. Remove from the prototype

- Unlock / lock and "Bottle unlocked" states
- Dose sheet "I took it" as the main path (keep only as manual fallback without a bottle)
- Ring now and Pause on the lock screen
- Old dose module (far / close layouts)
- Old onboarding routes (pairing, medication, timing, routine)
- Old Settings sections (cap 3D header, firmware, support pages): replaced by Profile, Alarm, Light, Your space

---

## 10. Build plan

1. Detection → Confirmation → Check-in (the core loop)
2. Control screen
3. Alarm settings (Smart nudge) and rules
4. Settings: Profile, Alarm, Light, Your space
5. Journal timeline and weekly report
6. Move 3D from SceneKit to RealityKit (AllTrails look: soft white blocks, ambient occlusion, grounding shadows, isometric camera, orange accent)
7. Location screen (You marker, path, modal)
8. Remove scrapped screens and routes

**Debug controls needed:** cap opened / tablet taken / opened without tablet ·
walk past bottle, walk away, leave home, arrive home · walk to bottle on the
Location screen · Smart nudge on/off and each step · seeded starting-SSRI week
for the weekly report.
