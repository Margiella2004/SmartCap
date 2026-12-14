# SmartCap feature map: the "bottle that senses" direction

Agreed December 10, 2026. Design decisions only; nothing below is built yet.
Each screen lists its buttons and controls, then what the prototype must do:

- **Reuse:** exists today, keep as is.
- **Change:** exists, needs reworking.
- **New:** must be built.
- **Remove:** scrap from the prototype.

The product idea: the bottle senses when you open it, how many tablets are left
and when. You never "operate" it to take a dose. You can find it, set its light
and sound, and log how you feel. One symptom state for now: starting an SSRI.

```text
Onboarding ─> App
              ├─ Today (tab)
              │    ├─ Bottle card ─> Control screen ─> Location screen
              │    ├─ Live dose screen (from Live Activity)
              │    └─ Confirmation ─> Check-in
              ├─ Journal (tab)
              │    ├─ Day timeline
              │    └─ Weekly report ─> Mood trend, Symptom trend, Share
              └─ Settings (tab)
                   └─ Reminders, Smart nudge, Quiet hours, Trusted contact, Privacy, Test mode
Lock screen: Live Activity, notifications
```

---

## 1. Lock screen

### Live Activity (dose window)
| Element | Behaviour |
|---|---|
| Status line | "Due now" → "Opened" → "Taken 8:12 · 27 left" |
| 3-node progress line | Due · Opened · Taken |
| Remind later | Mutes the nudge for this dose |
| Tap anywhere | Opens the live dose screen |

- **Reuse:** `Shared/DoseActivity.swift`, `SmartCapWidgets/DoseLiveActivity.swift`.
  The phases already exist in `DoseState.Phase` (`aboutToTake`, `capOpen`, `pillOut`, `taken`, `missed`, `away`).
- **Change:** go from four nodes to three; remove "Ring now" and "Pause" as lock-screen buttons (Ring moves into the app).

### Notifications
| Notification | When |
|---|---|
| "Time for your dose" | Window opens |
| "You just passed your medication" | Smart nudge, second pass (with vibration) |
| "Your dose is waiting at home" | Away during the window (once) |
| "Welcome back, your dose is still open" | Arrive home, window still open |
| Last call | 15 min before the window closes |

- **Reuse:** `Services/DoseNotifications.swift`, the ladder in `OnboardingModel+Ladder.swift`.
- **New:** the pass-by, away and welcome-back copy.

---

## 2. Today tab

### Home
| Element | Behaviour |
|---|---|
| Date and week strip | Pick a day; a check under taken days, a face under check-in days |
| Bottle card | Photo slot, status word, "27 left · taken 8:12", connection dot → Control screen |
| Check-in row | "How are you feeling?" → Check-in |
| Phase chip | "Week 1 · starting" → phase sheet |

- **Reuse:** `Screens/Home/HomeScreen.swift`, `WeekStrip`, phase chip and sheet.
- **Change:** `DoseCompactCard` becomes the bottle card; the full `DoseModule` sheet is replaced by the Control screen.

### Live dose screen (Uber-style; from the Live Activity)
| Element | Behaviour |
|---|---|
| Bottle image (top half) | Glows while due, closes with a check when taken |
| Status sheet | Status line plus the same 3-node line |
| Ring | Find sound plus flash |
| Close | Back to Home; the dose still records itself |

- **New** screen. It reads `DoseStore.state`.

### Control screen (Polestar, Tesla and Rivian style)
| Element | Behaviour |
|---|---|
| Back | To Home |
| Bottle illustration | Large; changes with state (due, taken, missed) |
| Status word | "Due" / "Taken" / "Missed", with "27 left · taken 8:12" |
| **Find** (round button) | Rings and flashes the bottle |
| **Light** (round button) | Tap: on / off. Long-press: colour, brightness, pattern |
| **Sound** (round button) | Tap: Smart nudge on / off. Long-press: Smart nudge page |
| Where is it (row) | "Kitchen counter" → Location screen |
| Quiet for today (toggle) | Silences the light and sound until tomorrow |
| Battery · Connected (status) | Read only |
| Tablets (row) | Recount, refill |
| Device (row) | Name, remove |

- **New** screen layout.
- **Reuse:** the Light and Sound pages in `Screens/Settings/SettingsPages.swift` (light patterns `pulse`, `breathe`, `steady`, `off`; tones `chime`, `softBell`, `rising`, `pulse`, `click`), `Services/TonePlayer.swift`, pills-left and refill pages, cap name page, `Debug` cap-connection toggles.
- **Remove:** lock and unlock, ring-the-cap as a reminder control, and dose time (lives in Reminders).

### Location screen (AllTrails style)
| Element | Behaviour |
|---|---|
| Back | To the Control screen |
| Isometric 3D home | The scanned model |
| You marker | Arrow with a facing cone; turns with the compass and moves as you walk |
| Dotted path | Through doorways from you to the bottle |
| Bottle marker | Pulses faster as you get closer |
| Compass button | North-up or face-up |
| Re-centre button | Back on you |
| View button | Isometric or flat top-down |
| Bottom modal, collapsed | "6 m │ Kitchen counter" with a ^ to expand |
| Bottom modal, expanded | Ring; It's not here; Last seen 8:12 AM; usual spot versus now with "Make this its spot" |
| Close to the bottle | Modal changes to "Right here" |
| Skipped the scan | No model: room and surface as text, plus Ring |

- **Reuse:** `Space/SpaceSceneView`, `SpaceSceneController` (has a top-down camera), `SpaceSceneBuilder`, `OrthoCamera`, the bottle spot (`chosenSpotID`), the "bottle moved" signal.
- **New:** the You marker and facing cone, the path through doorways, the proximity pulse, the bottom modal, and a debug "walk to bottle" to fake movement.
- **Real phone later:** compass (`CoreLocation` heading) and steps (`CoreMotion`) move the marker; Bluetooth strength corrects the distance. No AR.

### Confirmation screen (after the dose is detected)
| Element | Behaviour |
|---|---|
| Bottle illustration | Cap closed, with a check |
| Status word | "Taken" |
| Detail | "8:12 AM · 27 left"; the count ticks down by one |
| How are you feeling? (primary) | Opens the check-in |
| Not now | Back to Home |
| That wasn't a dose (link) | Undoes the record |
| After the check-in | "Saved to your timeline" |

- **New** screen.
- **Reuse:** `DoseStore.markTaken` and `undoTaken`.
- **Change:** what opens it. Today the dose sheet's "I took it" opens the check-in; detection should open the confirmation instead.

### "Did you take it?" (cap opened, count unchanged)
| Element | Behaviour |
|---|---|
| Yes | Records the dose and goes to the confirmation |
| No, just checking | Nothing recorded |

- **Reuse:** the `noPillTaken` warning already exists in `DoseState`.
- **New:** the prompt.

### Check-in (starting an SSRI)
| Element | Behaviour |
|---|---|
| Mood face and slider | As today |
| Symptom chips | Nausea, headache, trouble sleeping, drowsy, jittery or anxious, stomach upset, low appetite |
| Severity | None / mild / strong |
| Note | Optional |
| Save | To the day's record |
| Need help now? | Support endings; test mode blocks real calls and texts |

- **Reuse:** `Screens/Mood/MoodCheckIn.swift`, `SupportScreen`, `SupportRules`, `TestMode`.
- **Change:** the symptom list becomes the starting-SSRI set in a copy file marked `// needs clinician review`.

---

## 3. Journal tab

### Day timeline
| Element | Behaviour |
|---|---|
| Week strip | Pick a day |
| Dose entry | "Taken 8:12 · detected by your bottle" (or missed) |
| Check-in entry | Mood and symptoms, tap to edit |

- **Reuse:** `WeekSoFarScreen`, `DayDetailScreen`, `HistoryScreen`.
- **Change:** merge them into one timeline in a new tab.

### Weekly report
| Element | Behaviour |
|---|---|
| Week header | "Week 2 · Dec 8–14" with back and next |
| Doses | 6 of 7, with times on a dot strip |
| Mood trend | A bar or dot per day, plus one sentence |
| Symptom trend | Top symptoms and how they changed ("Nausea: 4 days → 1") |
| Reassurance line | Starting-SSRI copy, marked for clinician review |
| Share with prescriber | PDF |

- **New:** the weekly pages.
- **Reuse:** `PrescriberSummaryScreen` (the PDF), `WeekCardsList`, `EducationCopy`.

---

## 4. Settings tab

### Reminders
| Element | Behaviour |
|---|---|
| Dose window | Morning or night; time from the anchor activity |
| Change time | Anchor time question |
| Remind me when I get home | On or off |

- **Reuse:** `ReminderSettingsView`, `AnchorTimeScreen`.

### Smart nudge (Life Reset "Smart Alarm" plus Tide Guide)
| Element | Behaviour |
|---|---|
| Smart nudge | Toggle; **off by default** (opt-in) |
| When | The dose window (read only; set in Reminders) |
| First sound | Tone list with ▶ preview per row |
| If you walk past again: louder sound | Toggle |
| If you walk past again: vibrate phone | Toggle |
| Volume | Slider |
| Quiet hours | Time range |
| Only sound when I'm nearby | Locked on |

Rules:
1. **Pass the bottle in the window without taking it:** soft chime, once.
2. **Pass again, or 15 minutes later:** louder sound, phone vibrates, "You just passed your medication".
3. **Dose detected:** everything stops.
4. **Never sounds** during quiet hours, after the dose, or when your phone is out of range or away. The phone gets one quiet notification instead.
5. **The Find sound is separate.** It always plays when you press Ring, quiet hours included.

| Phone is… | Bottle | Phone |
|---|---|---|
| Next to it | Nudge plays | Vibrates on the second pass |
| Home, other room | Light only | Quiet notification |
| Away | Silent | "Your dose is waiting at home", once |
| Back home | Light glows | "Welcome back, your dose is still open" |

- **Reuse:** the tones, `quietHours`, `DoseState.Proximity` (`near`, `sameHome`, `outOfRange`), the arrive-home hook.
- **New:** the page, the pass-by trigger (proximity becoming `near` during the window), and escalation.

### Other settings
| Item | Status |
|---|---|
| Trusted contact, prescriber | Reuse |
| Privacy (lock-screen name, mood never on the lock screen) | Reuse |
| Test mode (no real calls or texts to 988, 741741, 911) | Reuse; stays on |
| 3D cap header with camera moves | Reuse on the Control screen, or cut |

---

## 5. Onboarding changes

| Step | Status |
|---|---|
| Welcome → medication → schedule → review → space → routine → place dose → anchor time | Reuse |
| Add your cap (pair) | Reuse |
| Screw-on and cap tutorial | Remove or shorten to one screen |
| New: "Want a gentle sound when you pass your bottle?" | New; "Not now" is the default |
| Trusted contact, scan choice, scan and AR | Reuse (scanner interactions still pending your walkthrough) |

---

## 6. Remove from the prototype

- Unlock, lock and the "Bottle unlocked" states.
- The dose sheet's "I took it" as the main way to record a dose. Keep it only as a manual fallback when there's no bottle.
- Ring-now and Pause on the lock screen.
- The `DoseModule` far and close layouts (replaced by the Control screen).
- Old onboarding routes: `pairing`, `medication`, `timing`, `routine`.

## 7. Debug controls needed

- Simulate: cap opened, tablet taken, cap opened with no tablet taken.
- Simulate: walk past the bottle (proximity becomes near), walk away, leave home, arrive home.
- Simulate: walk to the bottle on the Location screen.
- Set Smart nudge on or off; trigger each nudge step.
- Load the starting-SSRI week with seeded check-ins for the weekly report.

---

## Order of work (suggested)

1. Detection → confirmation → check-in (the core loop).
2. Control screen.
3. Smart nudge settings and rules.
4. Location screen.
5. Journal timeline and weekly report.
6. Remove the scrapped screens and routes.
7. Move the 3D scenes from SceneKit to RealityKit. Rebuild `Space/`
   (scene builder, camera, hit testing, miniature) with RealityKit's
   `RealityView`. The target look is AllTrails: white rounded blocks, soft
   ambient occlusion and grounding shadows, a pale ground, one orange accent
   for the bottle and path, an isometric camera, and springy camera moves.
   Do this before building the Location screen's marker and path, so they
   are built once.
