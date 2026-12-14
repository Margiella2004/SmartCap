# SmartCap: audit against the build brief

Checked on December 9, 2026, against "SmartCap: the complete build brief" (December 8, 2026), part by part.

- **Done** means it is built and I ran it, or a test covers it.
- **Partial** means it works but is simpler than the brief.
- **Missing** means it is not built.
- **Not verified** means it is built but I could not run it where it matters.

Last run: 216 unit tests and 4 UI tests pass; the app builds for the Simulator and for iPhone with no warnings.

## Deliberate departures (your decisions)

| Brief says | The app does | Why |
|---|---|---|
| Black, white and greys only; SF Pro; black primary button | Achoo brand colours, type and orange primary button | You chose to keep Achoo branding |
| Product art drawn in code | Named image slots (dashed boxes until you add images) | You said you will supply the artwork |
| Full dose module on Home | Compact card on Home; the full module opens as a sheet | You asked for this |
| Pills start at 25 | 30, and 25 only in seeded "used" states | Agreed at the start |

## Part 2. Tech stack and tokens

| Item | Status | Note |
|---|---|---|
| Swift 6, iOS 18, XcodeGen, Apple frameworks only | Done | |
| `LocationService` protocol, faked | Done | Added in this pass; location is never read |
| Info.plist strings, Live Activities, App Group | Done | |
| Time Sensitive Notifications capability | Missing | Needs your Apple Team ID; the level is set in code |
| Motion tokens, "Slow animations ×4", Reduce Motion | Done | A Reduce Motion preview toggle was added |
| Premade apartment, dorm, house, entryway | Done | |
| White maquette look | Partial | Edges softened; no ambient occlusion, bevels or ground disc |

## Part 4. Onboarding

| Item | Status | Note |
|---|---|---|
| Welcome, M1–M9, label scan, Your reason, Your space, Your routine | Done | Milestone 3; not re-audited line by line in this pass |
| Place your dose: drag, insertion line, tap fallback, bathroom note, Add another | Done | Drag checked in the Simulator |
| 7b time question: wheel, live sentence, It changes a lot, weekends | Done | |
| Pair-card entry animation | Partial | Rows fold away, then the next screen appears in place; not one continuous slide |
| Pairing P1–P7, E1–E4 | Done | Illustrations are empty slots, so no looping motion |
| Screw-on S1–S3, F1–F4, count compare, Skip for now | Done | Same |
| Cap tutorial, Skip | Done | Same |
| "Set up later" | Partial | Goes to trusted contact, skipping the tutorial (the brief says step 10) |
| Trusted contact, scan choice, skip-path suggestion | Done | Skip path now uses the spot engine |

## Part 5. The schedule

| Item | Status | Note |
|---|---|---|
| `ScheduleEngine`, all 12 test cases | Done | |
| Ladder: opens, cap light, reminder, cap sound, last call, close | Done | Ran at ×60 in the Simulator |
| Cap sound and last call firing | Not verified | Skipped in my run because the clock was in quiet hours; covered by engine tests only |
| Pause, quiet hours, away, arrive home | Done | Arrive-home path not run live |
| Learning card with dot plot, Move it, Keep | Done | |
| Reminder page in Settings | Done | |
| Time question again after a routine change | Done | |
| Morning ⇄ night change with warning | Done | Added in this pass |
| Notification copy and actions | Done | Copy unit-tested; delivery not checked on a phone |
| Time zone change | Partial | Recomputes on the system notice; the debug shift only moves the engine's calendar |

## Part 6. Scan and AR

| Item | Status | Note |
|---|---|---|
| Primers, fake scan, paused | Done | From earlier work |
| H3 white glow lines drawing on | Partial | The earlier reticle overlay, not traced room edges |
| H3b room scanned, rescan, docked thumbnail | Done | |
| H3c AR pins, carousel and fixed, edit sheet | Not verified | Runs over a still backdrop in the Simulator; never run on a phone |
| H3c-2 furniture strip with auto-accept | Done | Logic unit-tested |
| H3e dose ghost: keep, move, decide later, flagged surfaces | Not verified | Same; rules unit-tested |
| Ghost details: fill rising from the bottom, tilt, drop line, plane outline | Missing | The ghost swaps to solid; no drop line or tilt |
| H3d rooms list, clock button | Done | "Not scanned" rooms with "Scan this room" added in this pass |
| H5 processing | Done | |

## Part 7. 3D editor

| Item | Status | Note |
|---|---|---|
| Overview, room focus, top-down, drag with snapping | Done | The earlier editor, adapted |
| Tool stack exactly as specified | Partial | View switch and wrench at the top right; rotate buttons at the bottom |
| Intro orbit, wall cutaway, momentum spin | Missing | Rotation is in quarter turns |
| Suggested spot as a hollow ghost | Partial | A dashed bottle marker inside the room, plus a button in the overview |
| Activity capsules on furniture, anchor time on the anchor's | Done | Added in this pass |
| Routine ribbon | Done | Capsule pulse and bottle hop are missing |
| Undo for 4 seconds | Done | Added in this pass |
| "Take your dose after … instead?" | Done | |
| Fix your model | Partial | A list of furniture, not tap-the-piece |
| Save spot, Put it there now, Later | Done | No camera turn or pulsing ring on save |
| `SpotEngine`, all 10 test cases | Done | |

## Part 8. Keeping everything in step

| Item | Status | Note |
|---|---|---|
| `RoutineCoordinator` as the one place that recomputes | Done | |
| Worked examples 1–6 | Done | Covered by unit tests |
| Reorder, move dose, delete spot anchor | Done | Home cards for the last two |
| Add an activity in a new room | Done | Added in this pass |
| Rescan a room clears its pins and spot | Done | |
| Fix your model moves or drops pins | Done | |
| Morning ⇄ night marks pins as old | Done | Added in this pass |
| Cap detects the bottle moved | Done | Debug toggle only |

## Part 9. Home, Live Activity, Settings

| Item | Status | Note |
|---|---|---|
| Date heading, week strip, medication and cap rows | Done | |
| Days before setup blank | Done | |
| Face under a day with a check-in | Done | Added in this pass |
| Dose module layouts, far ⇄ close, cap animations | Not verified | Built before this brief; not re-checked line by line |
| Schedule line in the module | Done | Added in this pass |
| New and used states, one card at most, coach line | Done | All nine presets |
| Live Activity phases and buttons | Done | From earlier work |
| Starts at the reminder step | Done | |
| "Window closes at 10:00" in the last 15 minutes | Done | Added in this pass; not seen on a lock screen |
| Settings list, Sound, Light, 3D cap | Not verified | Built before this brief |
| Support section, Your space rows | Done | |

## Part 10. Mood journal

| Item | Status | Note |
|---|---|---|
| Screen 1: morphing face, sliders, shake | Done | UI test covers it |
| Screen 2: chips, side effects, strength, note | Done | |
| Four support endings | Done | |
| Test mode on every call, text and message | Done | UI test covers 988 and 741741 |
| Slides up after a dose; Check in row; skipped toast | Done | |
| Your week so far, empty state, Add for the last 7 days | Done | |
| Day page with peeking neighbours | Done | Reworked in this pass |
| Mood never on the lock screen | Done | Mood is kept out of the shared widget store's Live Activity content |

## Part 11. Teaching and motivation

| Item | Status | Note |
|---|---|---|
| `EducationCopy.swift`, all marked for clinician review | Done | |
| Phase chip and sheet | Done | |
| This week cards, dismiss, under-25 line | Done | |
| Feeling nothing yet? | Done | |
| Milestones, never streaks | Done | The drawing is an image slot, shown for a moment in place of the check |
| "Week 1 · one step at a time" on day 1 | Done | Added in this pass |
| Six-week summary with PDF share | Done | Share sheet not exercised |

## Part 12. Motion index

Not checked row by row at ×1 and ×4. Known gaps: illustration loops (no art yet), the pair-card slide, AR ghost details, editor orbit and pulses, the milestone stroke drawing, M5 sun and moon card motion, and M8's collapsing header. Everything else uses the motion tokens and follows Reduce Motion.

## Part 13. Testing tools

| Item | Status | Note |
|---|---|---|
| Jump list with sub-states | Done | Cap, fit, tutorial, scan stages, Home states and tiers added in this pass |
| Reset onboarding, today, everything | Done | Reset today added in this pass |
| Load profile (5 profiles) | Done | Added in this pass |
| Start date presets, dose change | Done | |
| Cap pairing and fit outcomes, cap events | Done | |
| Ladder speed, anchor soon, jump to step, seed taken times, learning card, quiet hours, time zone | Done | |
| AR toggles, snap radii, flagged routine, bottle moved, routine changed | Done | |
| Toggle the intro orbit | Missing | There is no intro orbit |
| Home presets, proximity, phases, triggers, Live Activity, history, pills left | Done | |
| Mood and education controls | Done | |
| Event log with export and participant ID | Done | Dose phase changes now carry their source |
| `TESTING.md` | Done | |

## Part 14. Definition of done

| Target | Status |
|---|---|
| Welcome to Home in under 6 minutes | Not measured |
| Time question in one spin and one tap | Done |
| A morning plays out at ×60 with everything agreeing | Partly seen: Home followed; notifications and the lock screen not checked |
| AR pin and ghost in under 20 seconds on your phone | Not verified |
| Changes propagate through the coordinator | Done |
| Every state reachable from the debug menu | Done, except the intro orbit |
| All unit tests pass | Done |
| No colour outside the tokens, no emoji, no all caps | Follows Achoo tokens, by your choice |
| Test mode on; no real call or text | Done |
| `TESTING.md` complete | Done |
