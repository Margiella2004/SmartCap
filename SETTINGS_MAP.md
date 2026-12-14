# SmartCap settings map

Drafted December 10, 2026. Companion to `FEATURE_MAP.md`. Nothing here is built.

> **Superseded for this pass.** The agreed settings are in `PRODUCT_SYSTEM_MAP.md`,
> section 6: Profile, Alarm, Light, Your space. This file stays as the backlog of
> depression-aware options (low-energy mode, take a break, trusted-contact levels,
> safety plan) for later passes.

Designed for someone starting an SSRI for depression. That changes the usual
device-app settings in four ways:

1. **Energy is low on bad days.** Every setting has a sensible default, and the
   app can offer a lighter mode rather than expect the person to configure it.
2. **No guilt.** No streaks, no "you failed", no red counts. Missed doses are
   facts with a next step, not scores.
3. **Safety is always one tap away**, and never buried in Settings.
4. **Privacy is personal and social.** Housemates, lock screens, a bottle that
   beeps. Medication and mood can be stigmatised.

Copy marked `// needs clinician review` or `// needs pharmacist review` must be
reviewed before real use. Test mode stays on.

Inspiration (Mobbin): Oura settings (General / Account / Data sharing, then
Face ID, Manage data, Delete account), Oura notifications (each toggle with one
line of explanation), Garmin (device hero at the top of settings), Eight Sleep
(device status section), Clue (passcode, hide data in widgets), How We Feel
(Face ID, download, "Delete all my data" with a clear warning, local hotlines),
Wysa (safety plan and grounding when you can't call).

---

## Structure

```text
Settings
├─ Header: name, "Week 2 · starting", Your bottle (status) ──> Control screen
├─ 1. Medication
├─ 2. Reminders and nudges
├─ 3. Check-ins and journal
├─ 4. Support and safety
├─ 5. Privacy and data
├─ 6. Accessibility
└─ 7. About and testing
Always visible, outside Settings: "Need help now?" on Home, Journal and check-in
```

---

## Header
| Element | Behaviour |
|---|---|
| Name and treatment week | "Week 2 · starting". Opens the phase sheet |
| Your bottle | Photo, "Connected · 82%". Opens the Control screen (light, sound, find, tablets, device all live there, not here) |

---

## 1. Medication
| Setting | Control | Default | Notes |
|---|---|---|---|
| Medication and strength | Row → edit | From onboarding | |
| Dose changed | Row → date and new strength | — | Restarts the "starting" phase and its symptom set |
| Tablets left | Row → recount or refill | From the bottle | |
| Low-tablet warning | Stepper | 7 days left | "Time to ask for a refill" |
| Prescriber | Name, phone or portal | — | Never contacted automatically |
| If you miss a dose | Info page | — | What to do; `// needs pharmacist review` |
| Stopping or changing | Info page | — | "Talk to your prescriber before stopping." Gives no tapering advice; `// needs clinician review` |

## 2. Reminders and nudges
| Setting | Control | Default | Notes |
|---|---|---|---|
| Dose window | Morning or night, time from the anchor activity | From onboarding | |
| Change when I take it | Anchor time question | — | |
| Smart nudge | Page (see `FEATURE_MAP.md`) | **Off** (opt-in) | Pass-by chime, then louder with vibration |
| Quiet hours | Time range | 10 PM – 7 AM | Find sound still works |
| Remind me when I get home | Toggle | On | Only if the window is still open |
| Notification wording | Discreet / Clear | **Discreet** | Discreet: "Your daily moment". Clear: "Time for your sertraline" |
| Most reminders per day | 1 / 2 / 3 | 2 | Caps the ladder so it never nags |
| Pause reminders | Today / 3 days / a week | — | For travel or a break; the bottle still records |
| Time zone travel | Keep home time / Follow local time | Follow local | |

## 3. Check-ins and journal
| Setting | Control | Default | Notes |
|---|---|---|---|
| When to ask | After my dose / Once a day at… / Only when I open it | After my dose | |
| What to track | Mood, symptoms, sleep, note (toggles) | Mood and symptoms | |
| Symptoms list | Starting-SSRI set, add or hide items | Starting set | `// needs clinician review` |
| Low-energy mode | Toggle | Off | One-tap check-in (mood face only), fewer prompts, no follow-ups. The app may **offer** it after several low days; it never turns on by itself |
| Take a break from check-ins | 3 days / a week / Until I turn it back on | — | Dose detection continues |
| Weekly report | Day of the week, on or off | Sunday, on | Shown as a card, not a push, unless chosen |
| Welcome back | Toggle | On | After days away: a gentle "Welcome back", no missed-day count |
| Milestones | Toggle | On | Never streaks |

## 4. Support and safety
| Setting | Control | Default | Notes |
|---|---|---|---|
| Need help now? | Page | Always on | 988 call, 741741 text, local hotlines; **also one tap from Home, Journal and check-in**. Test mode blocks real calls and texts |
| Safety plan | Page: warning signs, things that help, people to call, safe places | Empty | Based on the standard safety-plan structure; `// needs clinician review` |
| Grounding | Short exercise | — | For when calling feels like too much |
| Trusted contact | Name and number | — | Never contacted automatically |
| What they can see | Nothing / Missed 2+ days / Weekly dose summary | **Nothing** | Mood is never shared unless the person adds it to a share by hand |
| Prescriber summary | Generate PDF, choose weeks | — | Shared only by the person |
| Age range | Under 25 / 25 and over | Asked once | Under 25 adds the extra early-weeks monitoring line; `// needs clinician review` |

## 5. Privacy and data
| Setting | Control | Default | Notes |
|---|---|---|---|
| Face ID / passcode | Toggle | Off | Locks the Journal and check-ins |
| Medication name on lock screen | Toggle | **Off** | |
| Mood on lock screen | — | **Never** (not a setting) | |
| Hide data in widgets | Toggle | On | |
| App name in notifications | SmartCap / Neutral | SmartCap | |
| Apple Health | Toggle per item | Off | Medication log only; mood stays in the app |
| Download my data | Row | — | |
| Delete all my data | Row → confirmation | — | States clearly what is deleted and that it can't be undone |
| Where data lives | Info | — | "On this phone. Nothing leaves it unless you share it." |

## 6. Accessibility
| Setting | Control | Default |
|---|---|---|
| Text size | Follows system | System |
| Reduce motion | Follows system, with an override | System |
| Haptics | Toggle | On |
| Sound previews | Toggle | On |

## 7. About and testing
| Setting | Notes |
|---|---|
| Version, licences, terms, privacy policy | Standard |
| Test mode | On; turning it off needs a confirmation (debug only) |
| State controller | DEBUG builds only |

---

## States the settings must handle

| State | What the app does |
|---|---|
| Several low-mood days | Offers low-energy mode once; surfaces "Need help now?" more clearly; never alerts anyone automatically |
| Missed doses | Neutral wording; links "If you miss a dose"; no streak loss |
| Days without opening the app | No backlog; "Welcome back" |
| Dose change | Restarts the starting phase; asks once if symptoms should reset |
| Wants to stop the medication | Routes to the prescriber info; no tapering instructions |
| Shared home | Discreet wording, smart nudge off, lock-screen name off |
| Travelling | Pause reminders, time zone choice, away rules |
| Overwhelmed by notifications | Daily cap; one-tap "fewer reminders" from any notification |
| Crisis | Help is one tap from every main screen, works offline (numbers shown), test mode on in the prototype |

---

## Reuse in the prototype
- **Settings shell and rows:** `Screens/Settings/SettingsScreen.swift`, `SettingsMore.swift`, `SettingsPages.swift`.
- **Support pages:** `SupportSettingsPage` (trusted contact, prescriber, check-in reminders, reason, age range).
- **Quiet hours, reminder settings, pause length:** exist.
- **Lock-screen name:** exists (`lockScreenName`).
- **Support tiers and the under-25 line:** `Engines/SupportRules.swift`.
- **Crisis screens and test mode:** `Screens/Mood/SupportScreen.swift`, `Services/TestMode.swift`.

## New
- Low-energy mode, take a break, welcome back.
- Notification wording and the daily cap.
- Trusted-contact visibility levels.
- Safety plan and grounding.
- Face ID lock, hide in widgets, download and delete.
- Missed-dose and stopping info pages (copy needs review).
- Move device settings (light, sound, name, firmware) out of Settings into the Control screen.
