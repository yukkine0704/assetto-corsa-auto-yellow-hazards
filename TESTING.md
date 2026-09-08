# Test plan and validation record

## Release validation

AC Race Lights v0.1.0 is released as a complete version for league distribution.

Automated and runtime validation completed on 2026-08-23 and 2026-08-24:

- `npm run check:lua`: passed for all runtime and test Lua files.
- `npm test`: 25 deterministic pure-Lua scenarios passed.
- `tests/csp_smoke.lua`: passed against a mocked CSP lifecycle.
- `scripts/package.ps1`: generated and validated the Content Manager archive shape.
- CSP 0.2.11 b3465 compiled all 15 shipped Lua files and reported `Lua: <App: AC Race Lights> loaded and ready to run`.
- Offline Practice load smoke passed with `ks_mazda_mx5_cup` at `magione`; the app reset for the new session, armed a valid driving state, and saved its default storage without a Lua error.
- The temporary test `race.ini` was backed up and restored byte-for-byte after the run.

The maintainer subsequently exercised the app in real races and reports that the complete feature set operates correctly in live racing. This real-race validation supersedes the earlier practice-only behavior note and is the basis for publishing v0.1.0 as a complete release.

Remote visibility remains environment-dependent: CSP, the server, and the car determine whether other clients see local hazard and flash changes.

## Deterministic coverage

The automated suite covers:

- Manual > Incident > Yellow > Slow > Lapping arbitration.
- All module defaults, notification default, and advanced bounds.
- Immediate yellow activation, release delay, and yellow reappearance.
- Spin debounce, immediate strong reversed orientation, stopped activation, continuous recovery, no off-track-only trigger, and no reverse-gear trigger.
- Slow activation/recovery and direct Incident-to-Slow hazard continuity.
- Start/finish wrap, bounded timing history, and signed relative gaps.
- Lapping thresholds, completed-lap requirement, multiple-lap equivalence, pit-target exclusion, physically behind rejection, unlapping rejection, side-by-side suppression, closest target, multiple targets, per-target repeats, and immediate overtake completion.
- Exact incident and lapping scheduler phases, incident repeat period, cancellation, and tokenized lapping repeats.
- Pre-existing manual hazard preservation, explicit ownership verification, unsupported degradation, no transition flicker, manual release/timer/reevaluation, and normal-headlight exclusion.
- Pit guard and stationary pre-green Race guard.

## Runtime compatibility evidence

The shipped package has been loaded successfully on CSP 0.2.11 with the Kunos Mazda MX-5 Cup at Magione. Real-race validation confirms correct operation in live sessions as reported by the maintainer.

The app is designed to degrade safely when a car lacks a required capability:

- Without verified hazards, Yellow and Slow disable; Incident may continue with flash only.
- Without headlight flash capability, Lapping disables; Incident may continue with hazards only.
- Without usable AI-spline coordinates, spin/reversed orientation detection disables; stopped detection remains available.

## Online and replay behavior

The app is client-side and does not use networking. Every driver who wants the assistant installs it locally. It does not send custom packets, change server rules, or control another car.

Replication of hazards and momentary flash to remote clients, and behavior during replay playback, depend on CSP, the server, and the car configuration. League administrators should verify those details on their own target combination if remote visibility is part of their procedure.

## Release gate

The release gate for v0.1.0 is complete:

- Automated logic, Lua syntax, mocked lifecycle, and package validation passed.
- CSP runtime loading passed.
- Real-race validation passed according to the maintainer's report.
- Documentation, installation instructions, compatibility notes, and administrator rollout guidance are included in [README.md](README.md).

## Reproducing the automated checks

From the repository root:

```powershell
npm ci
npm run validate
powershell -NoProfile -File scripts/package.ps1
```
