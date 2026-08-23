# Test plan

## Automated preflight

Run from the repository root:

```powershell
npm ci
npm run check:lua
powershell -NoProfile -File scripts/package.ps1
```

`check:lua` parses every shipped Lua file using Lua 5.2 grammar. It does not emulate CSP APIs.

## In-game validation matrix

This repository does not include an Assetto Corsa installation, so the following tests remain a release-validation checklist rather than claimed test results.

| Area | Procedure | Expected result |
| --- | --- | --- |
| Practice | Trigger a yellow flag, wait 0.25 s, clear it | Hazards enable once and disable once after 0.10 s |
| Local simulation | Enable then disable **Simulate yellow flag locally** | Exercises the same debounce/controller path without changing CSP race state |
| Qualifying | Repeat the yellow transition | Same behavior when Qualifying is enabled |
| Race | Repeat several yellow events | One enable/disable pair per stable transition; no frame-by-frame toggling |
| Notifications default | Start with fresh CSP storage and leave **Show notifications** off | No toast, popup, HUD notice, or live status block appears; hazards and internal logs still transition normally |
| Notifications enabled | Enable **Show notifications**, then trigger and clear a yellow | One minimal `YELLOW FLAG` notice and one `CLEAR` notice appear |
| Notification deduplication | Hold the same yellow state for at least 30 seconds | No additional notice appears until the automatic hazard state changes |
| Rolling start | In a Race session, begin moving before green and exceed 5 km/h | Hazards enable once, stay enabled through formation pauses, then release at green/race start |
| Standing start | Start a normal grid race | Hazards must not arm before the green/start indication |
| Rolling threshold | Repeat formation test at 1, 5, and 10 km/h thresholds | Arming occurs only after the selected threshold |
| Pit lane | Enter pits during an active yellow with default settings | App-owned hazards are released; no re-enable in pit area |
| Reset | Reset/teleport during an active yellow | App-owned hazards are released |
| Session end | Finish or exit a session during yellow | App-owned hazards are released |
| Manual already on | Turn hazards on before a yellow | App does not change or later clear them |
| Advisory metadata | Use a car where manual hazards work but `hasTurningLights` reports false | App preserves manual hazards, then attempts and verifies explicit CSP control rather than failing immediately |
| Manual override | Let app enable hazards, then manually change indicators | App relinquishes ownership and does not reverse the manual choice |
| Overlapping reasons | Trigger/hold a yellow through a rolling-start transition | Hazards remain active until both the yellow and rolling-start reasons clear |
| Supported road car | Kunos road car with CSP indicators | Hazards are visible |
| Race car | Kunos race car with applicable CSP indicator config | No errors; hazards work only if supported |
| Mod car | CSP-enabled mod car | Hazards work if `hasTurningLights` is true |
| Unsupported car | Car without CSP turning lights | No crash; one non-intrusive unavailable notice, no control call |
| Online, local | Join a permitted online session | Confirm local behavior only |
| Online, remote | Have another CSP client observe the player car | Record whether lights replicate; do not claim synchronization without this test |
| Replay | Record a live yellow event and replay it; then open replay directly | Confirm app does not mutate replay when CSP exposes replay state; document recorded-light behavior separately |

## Log checks

Enable CSP Lua logging and confirm transitions contain a small number of messages such as:

```text
[AutoYellowHazards] Yellow flag detected
[AutoYellowHazards] Hazards enabled
[AutoYellowHazards] Yellow flag cleared
[AutoYellowHazards] Hazards disabled: yellow flag cleared
```

There must be no per-frame logging.
