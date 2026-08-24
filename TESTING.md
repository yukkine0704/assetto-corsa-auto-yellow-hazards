# Test plan and validation record

## Current evidence

Validated locally on 2026-08-23 and 2026-08-24:

- `npm run check:lua`: passed for all runtime and test Lua files.
- `npm test`: 25 deterministic pure-Lua scenarios passed.
- `tests/csp_smoke.lua`: passed against a mocked CSP lifecycle.
- `scripts/package.ps1`: generated and validated the Content Manager archive shape.
- Installed CSP 0.2.11 b3465 compiled all 15 shipped Lua files and reported `Lua: <App: AC Race Lights> loaded and ready to run`.
- Offline Practice load smoke passed with `ks_mazda_mx5_cup` at `magione`; the app reset for the new session, armed a valid driving state, and saved its default storage without a Lua error.
- The temporary test `race.ini` was backed up and restored byte-for-byte after the run (restored SHA-256 `3A223393D32DA54423BA7B6289360D21FF6798B5BA3BD0817299D71DAC1CA057`).

The runtime evidence proves package discovery, bytecode compilation, initialization, session-state arming, and settings persistence. It does **not** prove visible hazard/flash behavior: the unattended test car remained in a controlled one-car Practice setup and no manual driving inputs were generated. Items below remain explicitly marked when not run.

## Deterministic coverage

The automated suite covers:

- Manual > Incident > Yellow > Slow > Lapping arbitration.
- All module defaults, notification default, and advanced bounds.
- Immediate yellow activation, 0.5-second release, and yellow reappearance.
- Spin debounce, immediate strong reversed orientation, stopped activation, continuous recovery, no off-track-only trigger, and no reverse-gear trigger.
- Slow activation/recovery and direct Incident-to-Slow hazard continuity.
- Start/finish wrap, bounded timing history, and signed relative gaps.
- Lapping thresholds at 0.9/0.8/0.4 seconds, completed-lap requirement, multiple-lap equivalence, pit targets, physically behind rejection, unlapping rejection, side-by-side suppression, closest target, multiple targets, per-target repeats, and immediate overtake completion.
- Exact incident and lapping scheduler phases, incident repeat period, cancellation, and tokenized lapping repeats.
- Pre-existing manual hazard preservation, explicit ownership verification, unsupported degradation, no transition flicker, manual release/timer/reevaluation, and normal-headlight exclusion.
- Pit guard and stationary pre-green Race guard.

## Required in-game matrix

Record CSP version, car, track, session type, online/offline state, result, and relevant Lua-log lines for each run.

### Practice — LOAD SMOKE PASSED; BEHAVIOR NOT RUN

- Yellow activation/clear/reappearance.
- Spin and strong reversed Incident.
- Stopped on track and stopped off track.
- Slow activation and recovery.
- Confirm no lapping flashes.

### Qualifying — NOT RUN

- Yellow, Incident, and Slow Vehicle.
- Confirm no lapping flashes.

### Race — NOT RUN

- All four modules.
- Standing grid: no stopped/slow automation before active driving.
- Formation/rolling procedure: no false automation before authoritative start.

### Incident transitions — NOT RUN

- 61-degree orientation for less/more than 0.25 seconds.
- Full 180-degree reversal.
- Stopped on track and in gravel.
- Off-track while moving and aligned: no Incident.
- Reverse gear while aligned: no Incident.
- Recovered quickly, interrupted recovery, and slow rejoin.
- Incident to Slow, Incident to Yellow, Yellow to Slow: no hazard flicker.
- Repeating triple flash observed over at least 10 seconds.

### Lapping — NOT RUN

- Same-class and multiclass genuine lapping.
- One lap and multiple laps behind.
- Multiclass but same lap: no flash.
- Lapped car approaching from behind to unlap: no flash.
- Equal-speed target inside 0.8 seconds: flash without closing-speed requirement.
- Side-by-side suppression at left/right overlap.
- Immediate stop as target becomes physically behind.
- Two valid targets: closest first, next target immediate after overtake.
- Same target repeats at 5 seconds, never more frequently.
- Target entering/exiting pits remains eligible.
- Start/finish wrap at a short track and on a long track.

### Manual controls — NOT RUN

- Manual flash, hazards, left indicator, and right indicator during each automatic state.
- Automatic output releases and remains suppressed for 10 seconds.
- Existing condition resumes immediately after timeout.
- Manually enabled hazards are never cleared by the app.
- Normal headlight ON/OFF does not start Manual Override.
- Car-specific extended signal controls, where present.

### Guards — NOT RUN

- Enter player pit lane during each module: all automatic output stops.
- Leave pit lane into a still-active yellow: immediate reevaluation.
- Pause, replay, session results, loading/menu, reset/teleport, and AI control.
- Master OFF during hazards and midway through each flash sequence.

### Compatibility — NOT RUN

- Kunos road car with CSP indicators and flash.
- Kunos race car with no hazards.
- CSP-enabled mod car with full lighting.
- Car reporting inaccurate `hasTurningLights` but accepting explicit hazards.
- Car rejecting hazard command: one safe probe, then disabled.
- Car without flash capability: hazard-only Incident.
- Track with normal AI spline and a track with known spline anomalies.

### Online and replay — NOT RUN

- Local behavior on a server which permits CSP apps.
- Remote observer confirms or rejects hazard replication.
- Remote observer confirms or rejects momentary flash replication.
- Several clients running the app: no network or rule interaction.
- Live recording and replay playback: app does not introduce new output in replay.

## Release gate

Do not create the v0.1.0 Git tag or GitHub release until at minimum one compatible car completes Practice/Qualifying/Race safety tests, one multiclass Race completes the lapping matrix, pit/manual guards pass, and a second client records online visibility behavior.
